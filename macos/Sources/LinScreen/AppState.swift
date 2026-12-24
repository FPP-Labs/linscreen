import AppKit
import Combine
import Foundation
import UserNotifications

@MainActor
final class AppState: ObservableObject {
    @Published var config: AppConfig
    @Published var quickHotkeyRegistered: Bool = false
    @Published var editHotkeyRegistered: Bool = false
    @Published var hasScreenRecordingPermission: Bool = CaptureService.hasScreenCaptureAccess()
    @Published var isCapturing: Bool = false
    @Published var lastScreenshotURL: URL?
    @Published var statusMessage: String?
    @Published var statusIsError: Bool = false
    @Published var launchAtLoginError: String?

    private let hotkeyManager = HotkeyManager()
    private let captureService = CaptureService()
    private var editorController: EditorWindowController?

    init() {
        var loaded = ConfigStore.load()
        loaded.autostart = ConfigStore.isLaunchAtLoginEnabled || loaded.autostart
        self.config = loaded

        hotkeyManager.onQuick = { [weak self] in
            self?.takeScreenshot(editAfterCapture: false)
        }
        hotkeyManager.onEdit = { [weak self] in
            self?.takeScreenshot(editAfterCapture: true)
        }

        registerHotkeys()
    }

    func refreshPermissionStatus() {
        hasScreenRecordingPermission = CaptureService.hasScreenCaptureAccess()
    }

    func requestScreenRecordingPermission() {
        let granted = CaptureService.requestScreenCaptureAccess()
        hasScreenRecordingPermission = granted
        if !granted, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    func registerHotkeys() {
        if config.macQuickShortcut == config.macEditShortcut {
            quickHotkeyRegistered = hotkeyManager.register(shortcut: config.macQuickShortcut, for: .quick)
            hotkeyManager.unregister(.edit)
            editHotkeyRegistered = false
            return
        }
        quickHotkeyRegistered = hotkeyManager.register(shortcut: config.macQuickShortcut, for: .quick)
        editHotkeyRegistered = hotkeyManager.register(shortcut: config.macEditShortcut, for: .edit)
    }

    func updateQuickShortcut(_ shortcut: Shortcut) {
        config.macQuickShortcut = shortcut
        ConfigStore.save(config)
        registerHotkeys()
    }

    func updateEditShortcut(_ shortcut: Shortcut) {
        config.macEditShortcut = shortcut
        ConfigStore.save(config)
        registerHotkeys()
    }

    func resetQuickShortcut() {
        updateQuickShortcut(.defaultQuick)
    }

    func resetEditShortcut() {
        updateEditShortcut(.defaultEdit)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            try ConfigStore.syncLaunchAtLogin(enabled: enabled)
            config.autostart = enabled
            ConfigStore.save(config)
        } catch {
            launchAtLoginError = error.localizedDescription
            config.autostart = ConfigStore.isLaunchAtLoginEnabled
        }
    }

    func setSaveToDisk(_ enabled: Bool) {
        config.saveToDisk = enabled
        ConfigStore.save(config)
    }

    func setPlaySound(_ enabled: Bool) {
        config.playSound = enabled
        ConfigStore.save(config)
    }

    func openScreenshotsFolder() {
        let dir = ConfigStore.ensureScreenshotsDirectory()
        NSWorkspace.shared.open(dir)
    }

    func openLastScreenshot() {
        guard let url = lastScreenshotURL else { return }
        NSWorkspace.shared.open(url)
    }

    func takeScreenshot(editAfterCapture: Bool) {
        if isCapturing {
            captureService.cancelActiveCapture()
            isCapturing = false
            return
        }

        statusMessage = nil
        statusIsError = false
        isCapturing = true

        // Brief delay allows the menu bar popover to close cleanly before capture.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self else { return }
            self.captureService.captureInteractive(playSound: self.config.playSound) { [weak self] result in
                guard let self else { return }
                self.isCapturing = false
                self.refreshPermissionStatus()

                switch result {
                case .success(let image):
                    guard let image else { return } // cancelled by user
                    if editAfterCapture {
                        self.openEditor(with: image)
                    } else {
                        self.finalizeScreenshot(image)
                    }
                case .failure(let error):
                    if case .alreadyCapturing = error { return }
                    self.statusMessage = error.localizedDescription
                    self.statusIsError = true
                }
            }
        }
    }

    private func openEditor(with image: NSImage) {
        let controller = EditorWindowController(image: image) { [weak self] editedImage in
            self?.finalizeScreenshot(editedImage)
            self?.editorController = nil
        } onCancel: { [weak self] in
            self?.editorController = nil
        }
        self.editorController = controller
        controller.show()
    }

    private func finalizeScreenshot(_ image: NSImage) {
        let pngData = image.pngData()
        CaptureService.copyToClipboard(image: image, pngData: pngData)

        if config.saveToDisk, let pngData {
            do {
                let url = try CaptureService.saveScreenshot(pngData: pngData)
                lastScreenshotURL = url
                statusMessage = "Copied & saved \(url.lastPathComponent)"
                statusIsError = false
            } catch {
                statusMessage = "Copied to clipboard, but failed to save: \(error.localizedDescription)"
                statusIsError = true
            }
        } else {
            statusMessage = "Copied to clipboard"
            statusIsError = false
        }
    }

    func openSettingsWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "settings-window" || $0.title == "LinScreen — Settings" }) {
            window.makeKeyAndOrderFront(nil)
        }
    }
}
