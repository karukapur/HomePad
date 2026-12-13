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
        return "SQLite restore, Core ML y=\(y), synthetic JPEG and Vision passed"
    }
}
#endif
