import XCTest
import CryptoKit
@testable import PadDockCore

final class BenchmarkTests: XCTestCase {
    func testSmallWorkloads() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let db = Database(directory)
        let secret = SymmetricKey(size: .bits256)
        _ = try await db.execute(Data(#"{"action":"create"}"#.utf8), name: "bench", readOnly: false, secret: secret)
        let model = try Inference.load(url: nil, cpuOnly: true)
        let input = Data(#"{"inputs":{"x":7}}"#.utf8)
        let put = Data(#"{"action":"put","records":{"key":"value"}}"#.utf8)
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        let start = now()
        for _ in 0..<100 {
            _ = try await model.run(input)
        }
        let halfway = now()
        for _ in 0..<100 {
            _ = try await db.execute(put, name: "bench", readOnly: false, secret: secret)
        }
        let end = now()
        print("Benchmark ms · load", model.info.loadMs, "100 predictions", (halfway-start)*1000, "100 puts", (end-halfway)*1000)
    }
}
