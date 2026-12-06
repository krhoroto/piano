// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MoonlightCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MoonlightCore", targets: ["MoonlightCore"])],
    targets: [
        // Pure Swift domain logic: no UIKit/SwiftUI/CoreMIDI, so it builds and
        // tests on Linux/Windows toolchains as well as Xcode.
        .target(name: "MoonlightCore", resources: [.copy("Resources")]),
        .testTarget(name: "MoonlightCoreTests", dependencies: ["MoonlightCore"], resources: [.copy("Fixtures")]),
    ],
    swiftLanguageVersions: [.v5]
)
