// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "LeechCore",
    products: [.library(name: "LeechCore", targets: ["LeechCore"])],
    targets: [
        .target(name: "LeechCore"),
        .testTarget(name: "LeechCoreTests", dependencies: ["LeechCore"])
    ]
)
