import AppKit
import Carbon
import SwiftUI

struct ShortcutRecorderView: NSViewRepresentable {
    @Binding var shortcut: Shortcut
    var onShortcutChanged: (Shortcut) -> Void

    func makeNSView(context: Context) -> ShortcutRecorderField {
        let field = ShortcutRecorderField()
        field.shortcut = shortcut
        field.onCapture = { newShortcut in
            shortcut = newShortcut
            onShortcutChanged(newShortcut)
        }
        return field
    }

    func updateNSView(_ nsView: ShortcutRecorderField, context: Context) {
        if !nsView.isRecording {
            nsView.shortcut = shortcut
            nsView.needsDisplay = true
        }
    }
}

final class ShortcutRecorderField: NSView {
    var shortcut: Shortcut = .defaultQuick {
        didSet { needsDisplay = true }
    }
    var onCapture: ((Shortcut) -> Void)?
    private(set) var isRecording = false {
        didSet { needsDisplay = true }
    }

    override var acceptsFirstResponder: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 140, height: 32) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        isRecording = true
    }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        return super.resignFirstResponder()
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }

        if Int(event.keyCode) == kVK_Escape && event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty {
            isRecording = false
            window?.makeFirstResponder(nil)
            return
        }

        let mods = Shortcut.carbonModifiers(from: event.modifierFlags)
        let keyCode = UInt32(event.keyCode)

        guard Shortcut.isValidHotkey(keyCode: keyCode, modifiers: mods) else {
            NSSound.beep()
            return
        }

        let captured = Shortcut(keyCode: keyCode, modifiers: mods)
        shortcut = captured
        isRecording = false
        window?.makeFirstResponder(nil)
        onCapture?(captured)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording else {
            return super.performKeyEquivalent(with: event)
        }
        keyDown(with: event)
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: 7, yRadius: 7)

        let bgColor = isRecording
            ? NSColor.controlAccentColor.withAlphaComponent(0.14)
            : NSColor.controlBackgroundColor
        bgColor.setFill()
        path.fill()

        let strokeColor = isRecording
            ? NSColor.controlAccentColor
            : NSColor.separatorColor
        strokeColor.setStroke()
        path.lineWidth = isRecording ? 1.5 : 1.0
        path.stroke()

        let text = isRecording ? "Press shortcut…" : shortcut.displayString
        let textColor = isRecording ? NSColor.controlAccentColor : NSColor.labelColor
        let font = isRecording
            ? NSFont.systemFont(ofSize: 12.5, weight: .medium)
            : NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor
        ]
        let attributed = NSAttributedString(string: text, attributes: attrs)
        let size = attributed.size()
        let drawPoint = NSPoint(
            x: rect.minX + 12,
            y: rect.midY - size.height / 2
        )
        attributed.draw(at: drawPoint)
    }
}
