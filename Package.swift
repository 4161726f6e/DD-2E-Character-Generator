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
        .executable(name: "dd2e-rules", targets: ["RulesCLI"]),
    ],
    targets: [
        .target(name: "RulesEngine", path: "swift/Sources/RulesEngine"),
        .executableTarget(name: "RulesCLI", dependencies: ["RulesEngine"], path: "swift/Sources/RulesCLI"),
        .testTarget(name: "RulesEngineTests", dependencies: ["RulesEngine"], path: "swift/Tests/RulesEngineTests"),
    ]
)
