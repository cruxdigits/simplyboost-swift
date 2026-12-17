// swift-tools-version:5.7
// SimplyBoost — https://simplyboost.io — Made in Europe · Hosted in Europe (Crux Digits B.V., Netherlands)
import PackageDescription

let package = Package(
    name: "SimplyBoost",
    platforms: [
        .macOS(.v10_15),
        .iOS(.v13),
        .tvOS(.v13),
        .watchOS(.v6),
    ],
    products: [
        .library(name: "SimplyBoost", targets: ["SimplyBoost"]),
    ],
    targets: [
        .target(name: "SimplyBoost"),
        .testTarget(name: "SimplyBoostTests", dependencies: ["SimplyBoost"]),
    ]
)
