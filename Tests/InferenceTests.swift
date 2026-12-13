import XCTest
@testable import HomePadCore

final class InferenceTests: XCTestCase {
    func testDemo() async throws {
        let engine = try Inference.load(url: nil, cpuOnly: true)
        XCTAssertEqual(engine.info.inputs, ["x"])
        let result = try await engine.run(Data(#"{"inputs":{"x":7}}"#.utf8))
        let json = try JSONSerialization.jsonObject(with: result) as! [String: Any]
        let outputs = try XCTUnwrap(json["outputs"] as? [String: Double])
        XCTAssertEqual(try XCTUnwrap(outputs["y"]), 15, accuracy: 0.1)
        do { _ = try await engine.run(Data(#"{"inputs":{"z":1}}"#.utf8)); XCTFail() } catch {}
        let job = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await engine.run(Data(#"{"inputs":{"x":1}}"#.utf8))
        }
        do { _ = try await job.value; XCTFail() } catch is CancellationError {}
    }
}
