import Foundation
import ServiceManagement

struct AppConfig: Codable {
    var autostart: Bool
    var macQuickShortcut: Shortcut
    var macEditShortcut: Shortcut
    var saveToDisk: Bool
    var playSound: Bool

    static let defaultConfig = AppConfig(
        autostart: false,
        macQuickShortcut: .defaultQuick,
        macEditShortcut: .defaultEdit,
        saveToDisk: true,
        playSound: false
    )

    init(
        autostart: Bool = false,
        macQuickShortcut: Shortcut = .defaultQuick,
        macEditShortcut: Shortcut = .defaultEdit,
        saveToDisk: Bool = true,
        playSound: Bool = false
    ) {
        self.autostart = autostart
        self.macQuickShortcut = macQuickShortcut
        self.macEditShortcut = macEditShortcut
        self.saveToDisk = saveToDisk
        self.playSound = playSound
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        autostart = try container.decodeIfPresent(Bool.self, forKey: .autostart) ?? false
        macQuickShortcut = try container.decodeIfPresent(Shortcut.self, forKey: .macQuickShortcut) ?? .defaultQuick
        macEditShortcut = try container.decodeIfPresent(Shortcut.self, forKey: .macEditShortcut) ?? .defaultEdit
        saveToDisk = try container.decodeIfPresent(Bool.self, forKey: .saveToDisk) ?? true
        playSound = try container.decodeIfPresent(Bool.self, forKey: .playSound) ?? false
    }
}

enum ConfigStore {
    static let appVersion = "1.1.1"
    static let appURL = URL(string: "https://github.com/FPP-Labs/linscreen")!

    static var configDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/linscreen", isDirectory: true)
    }

    static var configFile: URL {
        configDirectory.appendingPathComponent("config.json")
    }

    static var screenshotsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures/LinScreen", isDirectory: true)
    }

    static func load() -> AppConfig {
        guard let data = try? Data(contentsOf: configFile),
              let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return .defaultConfig
        }
        return decoded
    }

    static func save(_ config: AppConfig) {
        do {
            try FileManager.default.createDirectory(at: configDirectory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: configFile, options: .atomic)
        } catch {
            NSLog("LinScreen: failed to save config: \(error.localizedDescription)")
        }
    }

    static func ensureScreenshotsDirectory() -> URL {
        let dir = screenshotsDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func syncLaunchAtLogin(enabled: Bool) throws {
        if #available(macOS 13.0, *) {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        }
    }

    static var isLaunchAtLoginEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }
}
