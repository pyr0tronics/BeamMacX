// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "BeamMacX",
  platforms: [
    .macOS(.v14)
  ],
  products: [
    .executable(name: "BeamMacX", targets: ["BeamMacX"])
  ],
  targets: [
    .executableTarget(
      name: "BeamMacX",
      path: "Sources/BeamMac"
    )
  ]
)
