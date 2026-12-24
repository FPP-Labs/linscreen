import SwiftUI

struct MenuBarView: View {
    @ObservedObject var appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button {
            appState.takeScreenshot(editAfterCapture: false)
        } label: {
            Label("Take screenshot", systemImage: "viewfinder")
        }
        .keyboardShortcut("s", modifiers: [.option, .shift])

        Button {
            appState.takeScreenshot(editAfterCapture: true)
        } label: {
            Label("Take & edit screenshot", systemImage: "pencil.and.outline")
        }
        .keyboardShortcut("e", modifiers: [.option, .shift])

        Divider()

        if let lastURL = appState.lastScreenshotURL {
            Button {
                appState.openLastScreenshot()
            } label: {
                Label("Open \(lastURL.lastPathComponent)", systemImage: "photo")
            }
        }

        Button {
            appState.openScreenshotsFolder()
        } label: {
            Label("Open Screenshots Folder", systemImage: "folder")
        }

        Divider()

        Button {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "settings")
        } label: {
            Label("Settings…", systemImage: "gearshape")
        }
        .keyboardShortcut(",", modifiers: .command)

        Divider()

        Button("Quit LinScreen") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}
