// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "LANTransfer",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "LANTransfer", targets: ["LANTransfer"])
    ],
    targets: [
        .target(
            name: "LANTransferCore",
            path: "Sources/LANTransferCore"
        ),
        .executableTarget(
            name: "LANTransfer",
            dependencies: ["LANTransferCore"],
            path: "Sources/LANTransfer"
        ),
        .executableTarget(
            name: "LANTransferChecks",
            dependencies: ["LANTransferCore"],
            path: "Tests/LANTransferTests"
        )
    ]
)
