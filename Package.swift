// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "InferenceProviderAssassin",
    platforms: [.macOS(.v15)],
    targets: [
        // Pure logic: parsing `top` output, formatting, building commands.
        .target(name: "AssassinCore"),
        // The menu bar app and everything with side effects.
        .executableTarget(
            name: "InferenceProviderAssassin",
            dependencies: ["AssassinCore"]
        ),
        .testTarget(
            name: "AssassinCoreTests",
            dependencies: ["AssassinCore"]
        ),
    ]
)
