// swift-tools-version: 6.4

import PackageDescription

/// The async and import rules the app target gets from Xcode's Approachable Concurrency and Member Import Visibility
/// settings in Swift 6 mode, so that core and app code follow the same rules.
let sharedSwiftSettings: [SwiftSetting] = [
  .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"),
  .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
  name: "DocsortCore",
  platforms: [.macOS(.v27)],
  products: [
    .library(name: "DocsortCore", targets: ["DocsortCore"])
  ],
  dependencies: [
    .package(url: "https://github.com/ordo-one/FuzzyMatch.git", exact: "1.4.0")
  ],
  targets: [
    .target(
      name: "DocsortCore",
      dependencies: [.product(name: "FuzzyMatch", package: "FuzzyMatch")],
      swiftSettings: sharedSwiftSettings),
    .testTarget(
      name: "DocsortCoreTests", dependencies: ["DocsortCore"],
      resources: [.copy("Destinations/Fixtures/destination-corpus.txt")],
      swiftSettings: sharedSwiftSettings),
  ]
)
