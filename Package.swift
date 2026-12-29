// swift-tools-version: 6.2
import PackageDescription

// The Apple SDK for apps that add this repository as a package. It takes the finished engine
// from the release. To work on the SDK, open packages/xvp-apple, which takes the one you built.
let package = Package(
    name: "XVP",
    defaultLocalization: "en",
    platforms: [.iOS(.v18), .macOS(.v15), .tvOS(.v18)],
    products: [.library(name: "XVP", targets: ["XVP"])],
    targets: [
        // `cargo xtask apple-pack` writes the address and the checksum.
        .binaryTarget(
            name: "XVPBridge",
            url: "https://github.com/xvpfoundation/xvp/releases/download/v0.3.1/XVPBridge.xcframework.zip",
            checksum: "f319bd4264dc2e820c8e5169b5946611bd46bc585178e8af33d18d6105f1665f"
        ),
        .target(
            name: "XVP", dependencies: ["XVPBridge"], path: "packages/xvp-apple/Sources/XVP",
            resources: [.copy("PrivacyInfo.xcprivacy"), .process("Resources")],
            linkerSettings: [
                .linkedFramework("VideoToolbox"), .linkedFramework("CoreText"),
                .linkedLibrary("c++"), .linkedLibrary("iconv")
            ]
        )
    ]
)
