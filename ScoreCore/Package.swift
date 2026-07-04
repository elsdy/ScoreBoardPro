// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "ScoreCore",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14),
    ],
    products: [
        .library(name: "ScoreCore", targets: ["ScoreCore"]),
    ],
    targets: [
        .target(
            name: "ScoreCore",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ScoreCoreTests",
            dependencies: ["ScoreCore"]
        ),
    ]
)
