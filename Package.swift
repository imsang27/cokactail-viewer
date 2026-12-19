// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TailRemoteViewer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "TailRemoteViewer",
            path: "Sources/TailRemoteViewer",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("WebKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
            ]
        )
    ]
)
