#if DEBUG
import CoreImage
import CryptoKit
import Foundation

/// Opt-in device checks. No inbound listener, private user files, camera or
/// stored credentials. Uses the same framework paths as the private routes.
public enum DeviceChecks {
    public static func run() async throws -> String {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        func db(_ action: String) async throws -> Data {
            try await Database(directory).execute(Data(action.utf8), name: "check", readOnly: false, secret: key)
        }
        _ = try await db(#"{"action":"create"}"#)
        _ = try await db(#"{"action":"put","records":{"probe":"fixture"}}"#)
        let sealed = directory.appendingPathComponent("check.sealed")
        let bytes = try Data(contentsOf: sealed)
        guard bytes.range(of: Data("fixture".utf8)) == nil else { throw Database.Failure.storage }
        #if os(iOS)
        let attributes = try FileManager.default.attributesOfItem(atPath: sealed.path)
        guard attributes[.protectionKey] as? FileProtectionType == .complete else { throw Database.Failure.storage }
        #endif
        do {
            _ = try await Database(directory).execute(Data(#"{"action":"list"}"#.utf8), name: "check",
                                                       readOnly: true, secret: SymmetricKey(size: .bits256))
            throw Database.Failure.storage
        } catch CryptoKitError.authenticationFailure {}
        let snapshot = try await db(#"{"action":"backup"}"#)
        let backup = try JSONDecoder().decode([String: String].self, from: snapshot)
        _ = try await db(#"{"action":"delete","key":"probe"}"#)
        guard let archive = backup["archive"] else { throw Database.Failure.storage }
        _ = try await db(#"{"action":"restore","archive":"\#(archive)"}"#)
        let rows = try await db(#"{"action":"list"}"#)
        guard String(decoding: rows, as: UTF8.self).contains("fixture") else { throw Database.Failure.storage }
        let model = try Inference.load(url: nil, cpuOnly: true)
        let result = try await model.run(Data(#"{"inputs":{"x":7}}"#.utf8))
        guard let json = try JSONSerialization.jsonObject(with: result) as? [String: Any],
              let values = json["outputs"] as? [String: Double], let y = values["y"], abs(y - 15) < 0.1
        else { throw Inference.Failure.unavailable }
        let input = CIImage(color: .blue).cropped(to: CGRect(x: 0, y: 0, width: 320, height: 240))
        let frame = try CameraFrame.encode(input, detect: true, context: CIContext())
        guard frame.faces == 0, CIImage(data: frame.jpeg)?.extent == input.extent else { throw URLError(.cannotDecodeContentData) }
        #if canImport(PadDockLinux) && os(iOS) && !targetEnvironment(simulator)
        print("PadDock Linux", await LinuxGuest.run())
        print("PadDock Linux", await LinuxGuest.run())
        #endif
        #if canImport(MLX)
        guard let demo = Bundle.module.url(forResource: "Linear", withExtension: "hpmlx", subdirectory: "Models") else { throw Inference.Failure.unavailable }
        for cpu in [true, false] {
            let network = try Inference.load(url: demo, cpuOnly: cpu)
            let data = try await network.run(Data(#"{"inputs":{"x":-7}}"#.utf8))
            guard let response = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let outputs = response["outputs"] as? [String: Double], outputs["y"] == -13 else { throw Inference.Failure.unavailable }
            print("PadDock MLX passed CPU only", cpu)
        }
        #endif
        #if canImport(llama)
        if CommandLine.arguments.contains("--profile-smol") { try await profile() }
        if let url = Bundle.module.url(forResource: "Test", withExtension: "gguf", subdirectory: "Models") {
            let digest = SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
            let input = try CompletionInput.parse(Data(#"{"model":"local-gguf","prompt":"hello","max_tokens":8}"#.utf8))
            for cpu in [true, false] {
                let engine = try GGUF(url: url, digest: digest, cpu: cpu, context: 512)
                let output = try await engine.generate(input) { _ in }
                guard output.generated == 8 else { throw Inference.Failure.unavailable }
                print("PadDock GGUF CPU only", cpu, "tokens", output.generated, "seconds", output.duration)
            }
        }
        #endif
        return "SQLite restore, Core ML y=\(y), synthetic JPEG and Vision passed"
    }
}
#endif
