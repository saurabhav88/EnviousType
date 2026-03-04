// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EnviousType",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "EnviousType",
            path: "Sources/EnviousType",
            exclude: ["App/Info.plist"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-sectcreate",
                              "-Xlinker", "__TEXT",
                              "-Xlinker", "__info_plist",
                              "-Xlinker", "Sources/EnviousType/App/Info.plist"]),
            ]
        ),
    ]
)
