import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var appState: AppState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep LinScreen as a clean menu bar utility (no Dock clutter).
        NSApp.setActivationPolicy(.accessory)

        let args = CommandLine.arguments
        if args.contains("--screenshot") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.appState?.takeScreenshot(editAfterCapture: false)
            }
        } else if args.contains("--edit-screenshot") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.appState?.takeScreenshot(editAfterCapture: true)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct LinScreenMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(appState: appState)
                .onAppear {
                    appDelegate.appState = appState
                }
        } label: {
            Image(systemName: "camera.viewfinder")
                .accessibilityLabel("LinScreen")
        }
        .menuBarExtraStyle(.menu)

        Window("LinScreen — Settings", id: "settings") {
            SettingsView(appState: appState)
                .onAppear {
                    appDelegate.appState = appState
                }
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 480, height: 560)
    }
}
