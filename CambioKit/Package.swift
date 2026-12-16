// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Cambio",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "CambioCore", targets: ["CambioCore"])
    ],
    targets: [
        .target(name: "CambioCore"),
        .testTarget(name: "CambioCoreTests", dependencies: ["CambioCore"])
    ]
)
