// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BuhoCloner",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LumaClean", targets: ["LumaCleanApp"]),
        .library(name: "LumaCleanCore", targets: ["LumaCleanCore"]),
        .executable(name: "BuhoCloner", targets: ["BuhoClonerApp"]),
        .library(name: "BuhoClonerCore", targets: ["BuhoClonerCore"])
    ],
    dependencies: [],
    targets: [
        .testTarget(name: "LumaCleanTests", dependencies: ["LumaCleanCore"], path: "Tests/LumaCleanTests"),
        .target(name: "LumaCleanCore", path: "Sources/LumaCleanCore"),
        .executableTarget(name: "LumaCleanApp", dependencies: ["LumaCleanCore"], path: "Sources/LumaCleanApp"),
        .target(
            name: "BuhoClonerCore",
            dependencies: [],
            path: "Sources/BuhoClonerCore"
        ),
        .executableTarget(
            name: "BuhoClonerApp",
            dependencies: ["BuhoClonerCore"],
            path: "Sources/BuhoClonerApp"
        )
    ]
)
