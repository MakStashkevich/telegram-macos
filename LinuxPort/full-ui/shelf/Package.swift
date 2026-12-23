// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "ShelfPack", products: [.library(name: "ShelfPack", targets: ["ShelfPack"])],
    targets: [.target(name: "CShelf"), .target(name: "ShelfPack", dependencies: ["CShelf"]),
              .testTarget(name: "ShelfTests", dependencies: ["ShelfPack"])], cxxLanguageStandard: .cxx17)
