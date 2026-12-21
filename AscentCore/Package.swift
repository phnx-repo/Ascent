// swift-tools-version:5.9
// AscentCore holds the game logic (no screens). It is kept separate from the
// app so GitHub can test it quickly on a Mac, without an iPhone simulator.
import PackageDescription

let package = Package(
    name: "AscentCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AscentCore", targets: ["AscentCore"]),
    ],
    targets: [
        .target(name: "AscentCore"),
        .testTarget(name: "AscentCoreTests", dependencies: ["AscentCore"]),
    ]
)
