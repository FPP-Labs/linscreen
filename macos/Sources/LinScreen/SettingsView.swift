import SwiftUI

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                headerView
                heroCard
                hotkeysCard
                if !appState.hasScreenRecordingPermission {
                    permissionCard
                }
                generalCard
                footerView
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .frame(minWidth: 440, idealWidth: 480, minHeight: 460)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            appState.refreshPermissionStatus()
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(alignment: .center, spacing: 12) {
            appIconView
                .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 1) {
                Text("LinScreen")
                    .font(.system(size: 20, weight: .bold))
                Text("Area screenshots in one click")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 5) {
                badge("v\(ConfigStore.appVersion)")
                badge("macOS · SwiftUI")
            }
        }
        .padding(.bottom, 2)
    }

    private var appIconView: some View {
        Group {
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0.08, green: 0.45, blue: 0.90))
                    Image(systemName: "camera.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.white)
                }
            }
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(Capsule().stroke(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 1))
            )
    }

    // MARK: - Hero Card

    private var heroCard: some View {
        card {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        appState.takeScreenshot(editAfterCapture: false)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "viewfinder")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Take screenshot")
                                .font(.system(size: 13.5, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        appState.takeScreenshot(editAfterCapture: true)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil.and.outline")
                                .font(.system(size: 13, weight: .medium))
                            Text("Take & edit")
                                .font(.system(size: 13.5, weight: .medium))
                        }
                        .frame(minWidth: 128)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }

                if let status = appState.statusMessage {
                    HStack(spacing: 6) {
                        Image(systemName: appState.statusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(appState.statusIsError ? Color.orange : Color.green)
                        Text(status)
                            .font(.system(size: 11.5))
                            .foregroundStyle(appState.statusIsError ? Color.orange : Color.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        if appState.lastScreenshotURL != nil && !appState.statusIsError {
                            Button("Show") {
                                appState.openLastScreenshot()
                            }
                            .buttonStyle(.link)
                            .font(.system(size: 11.5))
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Hotkeys Card

    private var hotkeysCard: some View {
        card {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Hotkeys")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text("Click a field and press the shortcut you want.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                hotkeyRow(
                    title: "Quick copy",
                    subtitle: "Select an area and copy straight to clipboard",
                    shortcut: Binding(
                        get: { appState.config.macQuickShortcut },
                        set: { appState.updateQuickShortcut($0) }
                    ),
                    isRegistered: appState.quickHotkeyRegistered,
                    onReset: { appState.resetQuickShortcut() }
                )

                Divider()

                hotkeyRow(
                    title: "Capture & edit",
                    subtitle: "Open the full-screen blur & annotation editor",
                    shortcut: Binding(
                        get: { appState.config.macEditShortcut },
                        set: { appState.updateEditShortcut($0) }
                    ),
                    isRegistered: appState.editHotkeyRegistered,
                    onReset: { appState.resetEditShortcut() }
                )

                if appState.config.macQuickShortcut == appState.config.macEditShortcut {
                    Label("Both actions use the same shortcut — choose distinct keys.", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private func hotkeyRow(
        title: String,
        subtitle: String,
        shortcut: Binding<Shortcut>,
        isRegistered: Bool,
        onReset: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .medium))
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                ShortcutRecorderView(shortcut: shortcut) { newValue in
                    shortcut.wrappedValue = newValue
                }
                .frame(width: 118, height: 30)

                Button("Reset", action: onReset)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

            HStack(spacing: 5) {
                Image(systemName: isRegistered ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(isRegistered ? Color.green : Color.orange)
                Text(isRegistered ? "Active globally" : "Shortcut unavailable or in use by another app")
                    .font(.system(size: 11))
                    .foregroundStyle(isRegistered ? Color.secondary : Color.orange)
            }
        }
    }

    // MARK: - Permission Card

    private var permissionCard: some View {
        card {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.orange)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Screen Recording Permission")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("Required on macOS to capture your screen areas.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Grant Access") {
                    appState.requestScreenRecordingPermission()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
    }

    // MARK: - General Card

    private var generalCard: some View {
        card {
            VStack(alignment: .leading, spacing: 12) {
                Text("General")
                    .font(.system(size: 13.5, weight: .semibold))

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Start on login")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("LinScreen will wait in the menu bar")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { appState.config.autostart },
                        set: { appState.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }

                if let err = appState.launchAtLoginError {
                    Text("Login item error: \(err)")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Save screenshots to disk")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Every shot is always copied to the clipboard")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { appState.config.saveToDisk },
                        set: { appState.setSaveToDisk($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Shutter sound")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Play the macOS capture sound after selecting an area")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { appState.config.playSound },
                        set: { appState.setPlaySound($0) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Screenshots folder")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("~/Pictures/LinScreen")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Open folder") {
                        appState.openScreenshotsFolder()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: - Footer

    private var footerView: some View {
        HStack(spacing: 6) {
            Text("LinScreen \(ConfigStore.appVersion)")
            Text("·")
            Button("GitHub") {
                openURL(ConfigStore.appURL)
            }
            .buttonStyle(.link)
            Text("·")
            Text("MIT")
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.secondary)
        .padding(.top, 2)
    }

    // MARK: - Card Container

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 1)
                    )
            )
    }
}
