// swift-tools-version: 6.0
//
// The Swift rules engine for the AD&D 2E character generator. It reads the same
// rules/*.json files as rules_engine.py and must reproduce every character in
// tests/corpus/characters.json. Package.swift sits at the repository root so an
// app can add this repository as a Swift package dependency.

import PackageDescription

let package = Package(
    name: "DD2ERules",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "RulesEngine", targets: ["RulesEngine"]),
        .library(name: "RollerKit", targets: ["RollerKit"]),
        .executable(name: "dd2e-rules", targets: ["RulesCLI"]),
    ],
    targets: [
        .target(name: "RulesEngine", path: "swift/Sources/RulesEngine"),
        .executableTarget(name: "RulesCLI", dependencies: ["RulesEngine"], path: "swift/Sources/RulesCLI"),
        .testTarget(name: "RulesEngineTests", dependencies: ["RulesEngine"], path: "swift/Tests/RulesEngineTests"),
        // What the iPhone app's screens show and do, kept out of SwiftUI so it builds and
        // is tested on Linux too. The app itself is in ios/.
        .target(name: "RollerKit", dependencies: ["RulesEngine"], path: "swift/Sources/RollerKit"),
        .testTarget(name: "RollerKitTests", dependencies: ["RollerKit"], path: "swift/Tests/RollerKitTests"),
    ]
)
