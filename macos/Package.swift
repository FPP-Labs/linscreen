// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LinScreen",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "LinScreen", targets: ["LinScreen"])
    ],
    targets: [
        .executableTarget(
            name: "LinScreen",
            path: "Sources/LinScreen",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreImage"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("UserNotifications")
            ]
        )
    ]
)
