// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShabbatTimesCore",
    products: [
        .library(name: "ShabbatTimesCore", targets: ["ShabbatTimesCore"]),
        .executable(name: "solar-year", targets: ["SolarYearCLI"])
    ],
    targets: [
        .target(name: "ShabbatTimesCore"),
        .executableTarget(name: "SolarYearCLI", dependencies: ["ShabbatTimesCore"]),
        .testTarget(name: "ShabbatTimesCoreTests", dependencies: ["ShabbatTimesCore"])
    ]
)
