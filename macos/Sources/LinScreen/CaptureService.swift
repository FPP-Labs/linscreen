import AppKit
import CoreGraphics
import Foundation

enum CaptureError: LocalizedError {
    case alreadyCapturing
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .alreadyCapturing:
            return "A screenshot capture is already in progress."
        case .failed(let message):
            return message
        }
    }
}

final class CaptureService {
    private let queue = DispatchQueue(label: "com.fpplabs.linscreen.capture", qos: .userInitiated)
    private var activeProcess: Process?
    private let lock = NSLock()

    static func hasScreenCaptureAccess() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    @discardableResult
    static func requestScreenCaptureAccess() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    func cancelActiveCapture() {
        lock.lock()
        let proc = activeProcess
        lock.unlock()
        proc?.terminate()
    }

    func captureInteractive(playSound: Bool, completion: @escaping (Result<NSImage?, CaptureError>) -> Void) {
        lock.lock()
        if activeProcess != nil {
            lock.unlock()
            completion(.failure(.alreadyCapturing))
            return
        }
        lock.unlock()

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("linscreen-capture-\(UUID().uuidString).png")

        queue.async { [weak self] in
            defer {
                try? FileManager.default.removeItem(at: tempURL)
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            var args = ["-i", "-t", "png"]
            if !playSound {
                args.append("-x")
            }
            args.append(tempURL.path)
            process.arguments = args

            let errPipe = Pipe()
            process.standardError = errPipe

            self?.lock.lock()
            self?.activeProcess = process
            self?.lock.unlock()

            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                self?.lock.lock()
                self?.activeProcess = nil
                self?.lock.unlock()
                DispatchQueue.main.async {
                    completion(.failure(.failed("Failed to launch screencapture: \(error.localizedDescription)")))
                }
                return
            }

            self?.lock.lock()
            self?.activeProcess = nil
            self?.lock.unlock()

            guard process.terminationStatus == 0 else {
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                // Non-zero exit without stderr or when file doesn't exist usually means user cancelled with Esc.
                if errText.isEmpty || process.terminationReason == .uncaughtSignal {
                    DispatchQueue.main.async { completion(.success(nil)) }
                } else {
                    DispatchQueue.main.async { completion(.failure(.failed(errText))) }
                }
                return
            }

            guard FileManager.default.fileExists(atPath: tempURL.path),
                  let image = NSImage(contentsOf: tempURL) else {
                // User pressed Escape or clicked away without selecting an area.
                DispatchQueue.main.async { completion(.success(nil)) }
                return
            }

            DispatchQueue.main.async {
                completion(.success(image))
            }
        }
    }

    static func copyToClipboard(image: NSImage, pngData: Data? = nil) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let data = pngData ?? image.pngData()
        if let data {
            pasteboard.setData(data, forType: .png)
        }
        pasteboard.writeObjects([image])
    }

    static func saveScreenshot(pngData: Data) throws -> URL {
        let dir = ConfigStore.ensureScreenshotsDirectory()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let baseName = "screenshot_\(formatter.string(from: Date()))"
        var url = dir.appendingPathComponent("\(baseName).png")
        var counter = 1
        while FileManager.default.fileExists(atPath: url.path) {
            url = dir.appendingPathComponent("\(baseName)_\(counter).png")
            counter += 1
        }
        try pngData.write(to: url, options: .atomic)
        return url
    }
}

extension NSImage {
    func pngData() -> Data? {
        if let cgImage = self.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let rep = NSBitmapImageRep(cgImage: cgImage)
            rep.size = self.size
            return rep.representation(using: .png, properties: [:])
        }
        guard let tiff = self.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return rep.representation(using: .png, properties: [:])
    }
}
