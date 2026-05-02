// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "speakloud",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .executable(
            name: "SpeakLoudApp",
            targets: ["SpeakLoudApp"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/soffes/HotKey", from: "0.2.1"),
        .package(url: "https://github.com/FluidInference/FluidAudio", revision: "14ddf5457e62adf402957ea832449fcd11cf0314"),
        .package(url: "https://github.com/mason-blumling/LiquidGlassKit", revision: "a668b6dd59633d6a59d7f97c46ab565d9703e69e"),
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "0.9.0")
    ],
    targets: [
        .executableTarget(
            name: "SpeakLoudApp",
            dependencies: [
                "FluidAudio",
                "HotKey",
                "LiquidGlassKit",
                .product(name: "WhisperKit", package: "WhisperKit")
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Packaging/Info.plist"
                ])
            ]
        ),
        .testTarget(
            name: "SpeakLoudAppTests",
            dependencies: ["SpeakLoudApp"]
        )
    ]
)
