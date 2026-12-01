// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "MsAdsSDK",
    platforms: [.iOS(.v13), .macOS(.v10_15)],
    products: [.library(name: "MsAdsSDK", targets: ["MsAdsSDK"])],
    targets: [
        .target(name: "MsAdsSDK", path: "Sources/MsAdsSDK"),
        .testTarget(name: "MsAdsSDKTests", dependencies: ["MsAdsSDK"], path: "Tests/MsAdsSDKTests"),
    ]
)
