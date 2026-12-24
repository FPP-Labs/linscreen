import AppKit
import CoreImage
import SwiftUI

enum EditorTool: String, CaseIterable, Identifiable {
    case blur
    case pen
    case highlight
    case rect
    case arrow

    var id: String { rawValue }

    var label: String {
        switch self {
        case .blur: return "Blur / Redact (B)"
        case .pen: return "Draw (P)"
        case .highlight: return "Highlight (H)"
        case .rect: return "Frame (R)"
        case .arrow: return "Arrow (A)"
        }
    }

    var systemImage: String {
        switch self {
        case .blur: return "drop.halffull"
        case .pen: return "pencil"
        case .highlight: return "highlighter"
        case .rect: return "rectangle"
        case .arrow: return "arrow.up.right"
        }
    }

    var shortcutKey: Character {
        switch self {
        case .blur: return "b"
        case .pen: return "p"
        case .highlight: return "h"
        case .rect: return "r"
        case .arrow: return "a"
        }
    }
}

enum BlurMode: String, CaseIterable, Identifiable {
    case gaussian
    case pixel
    case blackout

    var id: String { rawValue }

    var label: String {
        switch self {
        case .gaussian: return "Blur"
        case .pixel: return "Pixels"
        case .blackout: return "Block"
        }
    }
}

struct EditorPalette {
    static let colors: [NSColor] = [
        NSColor(srgbRed: 0.937, green: 0.267, blue: 0.267, alpha: 1.0), // #ef4444
        NSColor(srgbRed: 0.980, green: 0.800, blue: 0.082, alpha: 1.0), // #facc15
        NSColor(srgbRed: 0.231, green: 0.510, blue: 0.965, alpha: 1.0), // #3b82f6
        NSColor(srgbRed: 0.133, green: 0.773, blue: 0.369, alpha: 1.0), // #22c55e
        NSColor.white
    ]
}

final class EditorModel: ObservableObject {
    @Published var currentImage: NSImage
    @Published var tool: EditorTool = .blur
    @Published var blurMode: BlurMode = .gaussian
    @Published var blurStrength: CGFloat = 14
    @Published var strokeWidth: CGFloat = 4
    @Published var colorIndex: Int = 0
    @Published var canUndo: Bool = false

    // Live drag preview in normalized image coordinates (0...1, origin top-left)
    @Published var isDrawing = false
    @Published var startPoint: CGPoint = .zero
    @Published var endPoint: CGPoint = .zero
    @Published var freehandPoints: [CGPoint] = []

    private var history: [NSImage] = []
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    var currentColor: NSColor {
        EditorPalette.colors[max(0, min(EditorPalette.colors.count - 1, colorIndex))]
    }

    init(image: NSImage) {
        self.currentImage = image
        self.history = [image]
    }

    func undo() {
        guard history.count > 1 else { return }
        history.removeLast()
        if let last = history.last {
            currentImage = last
        }
        canUndo = history.count > 1
    }

    func adjustSize(delta: CGFloat) {
        if tool == .blur {
            blurStrength = max(4, min(36, (blurStrength + delta).rounded()))
        } else {
            strokeWidth = max(2, min(20, (strokeWidth + delta * 0.5).rounded()))
        }
    }

    func commitStroke() {
        guard let cgSource = currentImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            resetDrag()
            return
        }

        let width = CGFloat(cgSource.width)
        let height = CGFloat(cgSource.height)
        let imageRect = CGRect(x: 0, y: 0, width: width, height: height)

        let p1 = CGPoint(x: startPoint.x * width, y: (1 - startPoint.y) * height)
        let p2 = CGPoint(x: endPoint.x * width, y: (1 - endPoint.y) * height)

        let scaleFactor = max(1.0, width / max(1.0, currentImage.size.width))

        let colorSpace = cgSource.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: cgSource.width,
            height: cgSource.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            resetDrag()
            return
        }

        ctx.draw(cgSource, in: imageRect)

        switch tool {
        case .blur:
            let rect = CGRect(
                x: min(p1.x, p2.x),
                y: min(p1.y, p2.y),
                width: abs(p2.x - p1.x),
                height: abs(p2.y - p1.y)
            ).intersection(imageRect)
            if rect.width >= 2 && rect.height >= 2 {
                applyBlur(to: ctx, source: cgSource, rect: rect, scale: scaleFactor)
            }

        case .pen:
            drawFreehand(in: ctx, size: imageRect.size, color: currentColor, lineWidth: strokeWidth * scaleFactor)

        case .highlight:
            drawFreehand(
                in: ctx,
                size: imageRect.size,
                color: currentColor.withAlphaComponent(0.38),
                lineWidth: max(12, strokeWidth * 3.8) * scaleFactor
            )

        case .rect:
            let rect = CGRect(
                x: min(p1.x, p2.x),
                y: min(p1.y, p2.y),
                width: abs(p2.x - p1.x),
                height: abs(p2.y - p1.y)
            )
            if rect.width >= 2 || rect.height >= 2 {
                ctx.setStrokeColor(currentColor.cgColor)
                ctx.setLineWidth(strokeWidth * scaleFactor)
                ctx.setLineJoin(.round)
                ctx.stroke(rect)
            }

        case .arrow:
            drawArrow(in: ctx, from: p1, to: p2, color: currentColor, lineWidth: strokeWidth * scaleFactor)
        }

        if let outCG = ctx.makeImage() {
            let result = NSImage(cgImage: outCG, size: currentImage.size)
            currentImage = result
            history.append(result)
            canUndo = history.count > 1
        }
        resetDrag()
    }

    private func resetDrag() {
        isDrawing = false
        freehandPoints.removeAll()
    }

    private func drawFreehand(in ctx: CGContext, size: CGSize, color: NSColor, lineWidth: CGFloat) {
        guard freehandPoints.count >= 2 else { return }
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.beginPath()
        let first = freehandPoints[0]
        ctx.move(to: CGPoint(x: first.x * size.width, y: (1 - first.y) * size.height))
        for pt in freehandPoints.dropFirst() {
            ctx.addLine(to: CGPoint(x: pt.x * size.width, y: (1 - pt.y) * size.height))
        }
        ctx.strokePath()
    }

    private func drawArrow(in ctx: CGContext, from p1: CGPoint, to p2: CGPoint, color: NSColor, lineWidth: CGFloat) {
        let dx = p2.x - p1.x
        let dy = p2.y - p1.y
        if hypot(dx, dy) < 2 { return }
        let head = (10.0 + (lineWidth / 1.5)) * 1.4
        let angle = atan2(dy, dx)
        let shaftEnd = CGPoint(x: p2.x - cos(angle) * head * 0.65, y: p2.y - sin(angle) * head * 0.65)

        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: p1)
        ctx.addLine(to: shaftEnd)
        ctx.strokePath()

        ctx.setFillColor(color.cgColor)
        ctx.beginPath()
        ctx.move(to: p2)
        ctx.addLine(to: CGPoint(x: p2.x - head * cos(angle - .pi / 6), y: p2.y - head * sin(angle - .pi / 6)))
        ctx.addLine(to: CGPoint(x: p2.x - head * cos(angle + .pi / 6), y: p2.y - head * sin(angle + .pi / 6)))
        ctx.closePath()
        ctx.fillPath()
    }

    private func applyBlur(to ctx: CGContext, source: CGImage, rect: CGRect, scale: CGFloat) {
        switch blurMode {
        case .blackout:
            ctx.setFillColor(NSColor(srgbRed: 0.031, green: 0.039, blue: 0.055, alpha: 1.0).cgColor)
            ctx.fill(rect)

        case .pixel:
            let ciInput = CIImage(cgImage: source)
            let filter = CIFilter(name: "CIPixellate")
            filter?.setValue(ciInput, forKey: kCIInputImageKey)
            filter?.setValue(max(4.0, blurStrength * 0.9 * scale), forKey: kCIInputScaleKey)
            guard let output = filter?.outputImage?.cropped(to: ciInput.extent),
                  let rendered = ciContext.createCGImage(output, from: rect) else {
                return
            }
            ctx.draw(rendered, in: rect)

        case .gaussian:
            let ciInput = CIImage(cgImage: source).clampedToExtent()
            let filter = CIFilter(name: "CIGaussianBlur")
            filter?.setValue(ciInput, forKey: kCIInputImageKey)
            filter?.setValue(max(3.0, blurStrength * 0.7 * scale), forKey: kCIInputRadiusKey)
            guard let output = filter?.outputImage?.cropped(to: rect),
                  let rendered = ciContext.createCGImage(output, from: rect) else {
                return
            }
            ctx.draw(rendered, in: rect)
        }
    }
}
