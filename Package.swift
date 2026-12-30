// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SpanningTheStars",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "StarsCore", targets: ["StarsCore"]),
        .executable(name: "SpanningTheStars", targets: ["SpanningTheStars"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/sparkle-project/Sparkle",
            revision: "7653e0fd5fedeac1951de8059ca891396f8b808c" // 2.11.1
        ),
    ],
    targets: [
        .target(name: "StarsCore"),
        .executableTarget(
            name: "SpanningTheStars",
            dependencies: [
                "StarsCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            resources: [.copy("Resources/Art"), .copy("Resources/RULES.md"), .copy("Resources/AppIcon.svg")]
        ),
        .executableTarget(name: "Tournament", dependencies: ["StarsCore"]),
        .testTarget(name: "StarsCoreTests", dependencies: ["StarsCore"]),
        .testTarget(name: "SpanningTheStarsTests", dependencies: ["SpanningTheStars", "StarsCore"]),
    ],
    swiftLanguageModes: [.v6]
)
