// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SpideyPetApp",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SpideyCore", targets: ["SpideyCore"]),
        .executable(name: "SpideyPetApp", targets: ["SpideyPetApp"]),
    ],
    targets: [
        .target(
            name: "SpideyCore",
            path: "Sources/SpideyCore"
        ),
        .executableTarget(
            name: "SpideyPetApp",
            dependencies: ["SpideyCore"],
            path: "Sources/SpideyPetApp",
            resources: [
                .copy("Resources")
            ]
        ),
        .executableTarget(
            name: "SpideyCoreSelfTest",
            dependencies: ["SpideyCore"],
            path: "Sources/SpideyCoreSelfTest"
        ),
    ]
)
