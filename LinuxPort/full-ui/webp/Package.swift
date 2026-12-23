// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "libwebp",
    products: [.library(name: "libwebp", targets: ["libwebp"])],
    dependencies: [.package(path: "../../packages/PlatformServices")],
    targets: [
        .systemLibrary(name: "CWebP"),
        .target(name: "libwebp", dependencies: ["CWebP","PlatformServices"]),
        .testTarget(name: "libwebpTests", dependencies: ["libwebp","PlatformServices"])
    ])
