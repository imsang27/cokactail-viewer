// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CokacRemoteViewer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "CokacRemoteViewer",
            path: "Sources/CokacRemoteViewer",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("WebKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
            ]
        ),
        .testTarget(
            name: "CokacRemoteViewerTests",
            dependencies: ["CokacRemoteViewer"],
            path: "Tests/KeyRouterTests"
        ),
    ]
)
