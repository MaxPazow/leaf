// swift-tools-version: 5.10

import PackageDescription

let package = Package(
  name: "Leaf",
  platforms: [
    .macOS(.v14),
  ],
  products: [
    .executable(name: "Leaf", targets: ["Leaf"]),
  ],
  targets: [
    .executableTarget(
      name: "Leaf",
      path: "native/Sources/Leaf",
      linkerSettings: [
        .linkedFramework("AppKit"),
        .linkedFramework("WebKit"),
      ]
    ),
  ]
)
