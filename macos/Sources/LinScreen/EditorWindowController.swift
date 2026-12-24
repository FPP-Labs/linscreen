import AppKit
import Carbon
import SwiftUI

final class EditorWindow: NSWindow {
    var onKeyEvent: ((NSEvent) -> Bool)?
    var onScrollEvent: ((NSEvent) -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func keyDown(with event: NSEvent) {
        if let handled = onKeyEvent?(event), handled {
            return
        }
        super.keyDown(with: event)
    }

    override func scrollWheel(with event: NSEvent) {
        onScrollEvent?(event)
    }
}

final class EditorWindowController {
    private let model: EditorModel
    private let onDone: (NSImage) -> Void
    private let onCancel: () -> Void
    private var window: EditorWindow?

    init(image: NSImage, onDone: @escaping (NSImage) -> Void, onCancel: @escaping () -> Void) {
        self.model = EditorModel(image: image)
        self.onDone = onDone
        self.onCancel = onCancel
    }

    func show() {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
            ?? NSScreen.main
            ?? NSScreen.screens.first!

        let view = EditorView(
            model: model,
            onDone: { [weak self] img in
                self?.close()
                self?.onDone(img)
            },
            onCancel: { [weak self] in
                self?.close()
                self?.onCancel()
            }
        )

        let window = EditorWindow(
            contentRect: screen.frame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(srgbRed: 0.05, green: 0.06, blue: 0.08, alpha: 1.0)
        window.contentView = NSHostingView(rootView: view)

        window.onKeyEvent = { [weak self] event in
            self?.handleKey(event) ?? false
        }
        window.onScrollEvent = { [weak self] event in
            guard let self else { return }
            let delta = event.scrollingDeltaY
            if abs(delta) > 0.2 {
                self.model.adjustSize(delta: delta > 0 ? 1 : -1)
            }
        }

        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.setFrame(screen.frame, display: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.orderOut(nil)
        window?.close()
        window = nil
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if Int(event.keyCode) == kVK_Escape {
            close()
            onCancel()
            return true
        }
        if Int(event.keyCode) == kVK_Return || Int(event.keyCode) == kVK_ANSI_KeypadEnter {
            let img = model.currentImage
            close()
            onDone(img)
            return true
        }

        if let chars = event.charactersIgnoringModifiers?.lowercased() {
            if (mods.contains(.command) || mods.contains(.control)) && chars == "z" {
                model.undo()
                return true
            }
            switch chars {
            case "b": model.tool = .blur; return true
            case "p": model.tool = .pen; return true
            case "h": model.tool = .highlight; return true
            case "r": model.tool = .rect; return true
            case "a": model.tool = .arrow; return true
            case "1": model.colorIndex = 0; return true
            case "2": model.colorIndex = 1; return true
            case "3": model.colorIndex = 2; return true
            case "4": model.colorIndex = 3; return true
            case "5": model.colorIndex = 4; return true
            default: break
            }
        }
        return false
    }
}
