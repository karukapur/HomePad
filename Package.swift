// swift-tools-version: 6.2
import PackageDescription
import Foundation

let withMLX = FileManager.default.fileExists(atPath: URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().appendingPathComponent("LocalEngines/MLX.enabled").path)
let mlxPackages: [Package.Dependency] = withMLX ? [
    .package(url: "https://github.com/ml-explore/mlx-swift.git", revision: "5062160f61fc7e5d9e0612ad507f3b412085200b"),
    .package(url: "https://github.com/apple/swift-numerics", exact: "1.1.1")
] : []
let mlxProducts: [Target.Dependency] = withMLX ? [.product(name: "MLX", package: "mlx-swift")] : []
let guestPath = "LocalEngines/HomePadLinux.xcframework"
let hasGuest = FileManager.default.fileExists(atPath: URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().appendingPathComponent(guestPath).path)
let guestTargets: [Target] = hasGuest ? [.binaryTarget(name: "HomePadLinux", path: guestPath)] : []
let guestProducts: [Target.Dependency] = hasGuest ? [.target(name: "HomePadLinux", condition: .when(platforms: [.iOS]))] : []
let llamaPath = "LocalEngines/llama.xcframework"
let hasLlama = FileManager.default.fileExists(atPath: URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().appendingPathComponent(llamaPath).path)
let engines: [Target] = hasLlama ? [.binaryTarget(name: "llama", path: llamaPath)] : []
let frameworks: [LinkerSetting] = hasLlama ? [
    .linkedLibrary("c++"), .linkedFramework("Accelerate"), .linkedFramework("MetalKit"), .linkedFramework("Metal")
] : []
let package = Package(
    name: "HomePadCore",
    platforms: [.macOS(.v14), .iOS(withMLX ? .v17 : .v16)],
    products: [.library(name: "HomePadCore", targets: ["HomePadCore"])],
    dependencies: mlxPackages + [
        .package(url: "https://github.com/apple/swift-nio-ssh.git", revision: "787f7de9f6b952338cb4af7378fe12ad111c1804"),
        .package(url: "https://github.com/apple/swift-nio.git", exact: "2.106.0"),
        .package(url: "https://github.com/swhitty/FlyingFox.git", revision: "d7eeb6778b281b9c5705f9855db51d287faae89e")],
    targets: guestTargets + engines + [
        .target(name: "HomePadCore", dependencies: guestProducts + mlxProducts + [
            "FlyingFox", .product(name: "NIOSSH", package: "swift-nio-ssh"),
            .product(name: "NIOCore", package: "swift-nio"), .product(name: "NIOPosix", package: "swift-nio")
        ] + (hasLlama ? [.target(name: "llama")] : []), path: "HomePad/Core", resources: [.process("Dashboard"), .copy("Runtime"), .copy("Models")], linkerSettings: frameworks),
        .testTarget(name: "CoreTests", dependencies: ["HomePadCore"], path: "Tests")
    ], swiftLanguageModes: [.v5])
