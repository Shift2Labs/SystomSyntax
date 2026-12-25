// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SystomSyntax",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "SystomSyntax",
            targets: ["SystomSyntax"]
        )
    ],
    targets: [
        .target(
            name: "SystomSyntax"
        ),
        .testTarget(
            name: "SystomSyntaxTests",
            dependencies: ["SystomSyntax"]
        )
    ]
)
