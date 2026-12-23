// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "TGGifConverter", products: [.library(name: "TGGifConverter", targets: ["TGGifConverter"])],
    dependencies: [.package(path: "../PlatformServices")],
    targets: [.target(name: "TGGifConverter", dependencies: ["PlatformServices"]),
              .testTarget(name: "GifTests", dependencies: ["TGGifConverter","PlatformServices"])])
