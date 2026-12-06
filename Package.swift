// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Signet",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Signet",
            path: "Sources/Signet",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(
            name: "SignetTests",
            dependencies: ["Signet"],
            path: "Tests/SignetTests"
        ),
    ]
)
