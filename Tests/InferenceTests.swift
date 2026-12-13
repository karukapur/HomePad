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

final class DenseImportTests: XCTestCase {
    func testShapes() throws {
        let valid = #"{"inputs":["z","x"],"outputs":["y"],"layers":[{"weights":[1,2],"bias":[3]}]}"#
        let model = try DenseModel.parse(Data(valid.utf8))
        XCTAssertEqual(model.inputs, ["z","x"])
        for invalid in [valid.replacingOccurrences(of: "[1,2]", with: "[1]"),
                        valid.replacingOccurrences(of: "[3]", with: "[]"),
                        valid.replacingOccurrences(of: "\"z\"", with: "\"x\"")] {
            XCTAssertThrowsError(try DenseModel.parse(Data(invalid.utf8)))
        }
        XCTAssertThrowsError(try DenseModel.parse(Data(count: 1048577)))
    }
}
