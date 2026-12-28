// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "UseDesk_SDK_Swift",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "UseDesk_SDK_Swift", targets: ["UseDesk_SDK_Swift"])
    ],
    dependencies: [
        .package(url: "https://github.com/socketio/socket.io-client-swift", from: "16.1.0"),
        .package(url: "https://github.com/Alamofire/Alamofire", from: "5.9.0"),
        .package(url: "https://github.com/bmoliveira/MarkdownKit", from: "1.7.1"),
        .package(url: "https://github.com/ashleymills/Reachability.swift", from: "5.2.0"),
        .package(url: "https://github.com/scinfu/SwiftSoup", from: "2.7.0"),
    ],
    targets: [
        .target(
            name: "UseDesk_SDK_Swift",
            dependencies: [
                .product(name: "SocketIO", package: "socket.io-client-swift"),
                "Alamofire",
                "MarkdownKit",
                .product(name: "Reachability", package: "Reachability.swift"),
                "SwiftSoup",
            ],
            path: ".",
            exclude: [
                // Used only by CocoaPods (umbrella header); SPM targets can't mix Swift and C headers.
                "UseDesk/Classes/UseDesk_SDK_Swift-UseDesk-Bridging-Header.h",
                // The target path is the repo root, so everything that is not part of the SDK
                // must be excluded, otherwise SPM picks up e.g. Example's .lproj as resources.
                "Example",
                "UseDesk/Tests",
                "patches",
                "UseDesk.xcodeproj",
                "_Pods.xcodeproj",
                "Info.plist",
                "LICENSE",
                "Podfile",
                "README.md",
                "README_RU.md",
                "UseDesk_SDK_Swift-UseDesk-Bridging-Header.h",
                "UseDesk_SDK_Swift.podspec",
                "project.yml",
            ],
            sources: ["Core", "UseDesk/Classes"],
            resources: [
                .process("UseDesk/Assets/Assets.xcassets"),
                .process("UseDesk/Resources"),
                .copy("PrivacyInfo.xcprivacy"),
            ]
        )
    ]
)
