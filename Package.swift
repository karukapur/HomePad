// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "HomePadCore",
    platforms: [.macOS(.v14), .iOS(.v16)],
    products: [.library(name: "HomePadCore", targets: ["HomePadCore"])],
    dependencies: [
        .package(url: "https://github.com/apple/swift-nio-ssh.git", revision: "787f7de9f6b952338cb4af7378fe12ad111c1804"),
        .package(url: "https://github.com/apple/swift-nio.git", exact: "2.106.0"),
        .package(url: "https://github.com/swhitty/FlyingFox.git", revision: "d7eeb6778b281b9c5705f9855db51d287faae89e")],
    targets: [
        .target(name: "HomePadCore", dependencies: [
            "FlyingFox", .product(name: "NIOSSH", package: "swift-nio-ssh"),
            .product(name: "NIOCore", package: "swift-nio"), .product(name: "NIOPosix", package: "swift-nio")
        ], path: "HomePad/Core", resources: [.process("Dashboard"), .copy("Runtime"), .copy("Models")]),
        .testTarget(name: "CoreTests", dependencies: ["HomePadCore"], path: "Tests")
    ], swiftLanguageModes: [.v5])
