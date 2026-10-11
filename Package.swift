// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LayaLocal",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LayaLocal", targets: ["LayaLocal"])
    ],
    targets: [
        .executableTarget(
            name: "LayaLocal",
            path: "Sources/LayaLocal"
        )
    ]
)
