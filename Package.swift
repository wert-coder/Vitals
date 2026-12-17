// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Vitals",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .target(
            name: "CSensors",
            path: "Sources/CSensors",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation")
            ]
        ),
        .executableTarget(
            name: "Vitals",
            dependencies: ["CSensors"],
            path: "Sources/Vitals",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)
