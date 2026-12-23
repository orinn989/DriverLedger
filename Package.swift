// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "DriveLedger",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "DriveLedgerDomain", targets: ["DriveLedgerDomain"])],
  targets: [
    .target(name: "DriveLedgerDomain"),
    .testTarget(name: "DriveLedgerDomainTests", dependencies: ["DriveLedgerDomain"]),
  ]
)
