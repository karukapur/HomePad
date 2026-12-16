import XCTest
import CryptoKit
@testable import PadDockCore

final class GGUFTests: XCTestCase {
    func testBounds() throws {
        for invalid in [#"{"model":"other","prompt":"Hello"}"#, #"{"model":"local-gguf","prompt":"x","max_tokens":257}"#,
                        #"{"model":"local-gguf","prompt":"x","unknown":1}"#, #"{"model":"local-gguf","prompt":""}"#] {
            XCTAssertThrowsError(try CompletionInput.parse(Data(invalid.utf8)))
        }
    }
    #if canImport(llama)
    func testNativeGeneration() async throws {
        guard let file = ProcessInfo.processInfo.environment["HP_GGUF"] else { throw XCTSkip("Set HP_GGUF to the local fixture") }
        let url = URL(fileURLWithPath: file)
        let digest = SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
        XCTAssertThrowsError(try GGUF(url: url, digest: String(repeating: "0", count: 64), cpu: true, context: 512))
        let input = try CompletionInput.parse(Data(#"{"model":"local-gguf","prompt":"hello","max_tokens":8}"#.utf8))
        for cpu in [true, false] {
            let engine = try GGUF(url: url, digest: digest, cpu: cpu, context: 512)
            let result = try await engine.generate(input) { _ in }
            XCTAssertEqual(result.generated, 8)
            XCTAssertFalse(result.text.isEmpty)
            print("GGUF requested CPU only", cpu, "tokens", result.generated, "elapsed", result.duration)
            let cancelled = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                return try await engine.generate(input) { _ in }
            }
            do { _ = try await cancelled.value; XCTFail() } catch is CancellationError {}
        }
    }
    #endif
}
