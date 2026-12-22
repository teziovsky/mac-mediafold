// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Mediafold",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Mediafold", targets: ["Mediafold"]),
    ],
    dependencies: [
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", from: "0.63.3"),
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0"),
    ],
    targets: [
        .executableTarget(
            name: "Mediafold",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Mediafold",
            exclude: [
                "Info.plist",
                "Assets.xcassets",
                "Resources",
                "Mediafold.entitlements",
                "InfoPlist.xcstrings",
            ],
            resources: [.process("Localization/Localizable.xcstrings")],
            linkerSettings: [
                .linkedFramework("Photos"),
                .linkedFramework("AppKit"),
                .linkedFramework("QuickLookUI"),
                .linkedFramework("Quartz"),
            ],
            plugins: [
                .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins"),
            ]
        ),
        .testTarget(
            name: "MediafoldTests",
            dependencies: ["Mediafold"],
            path: "Tests/MediafoldTests"
        ),
    ]
)
