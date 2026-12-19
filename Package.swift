// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShabbatTimesCore",
    products: [.library(name: "ShabbatTimesCore", targets: ["ShabbatTimesCore"])],
    targets: [
        .target(name: "ShabbatTimesCore"),
        .testTarget(name: "ShabbatTimesCoreTests", dependencies: ["ShabbatTimesCore"])
    ]
)
