import XCTest
import CryptoKit
@testable import HomePadCore

final class DatabaseTests: XCTestCase {
    func testArchiveAndPolicy() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let key = SymmetricKey(size: .bits256)
        func call(_ json: String, _ denied: Bool = false, name: String = "notes") async throws -> String {
            let data = try await Database(folder).execute(Data(json.utf8), name: name, readOnly: denied, secret: key)
            return String(decoding: data, as: UTF8.self)
        }
        _ = try await call(#"{"action":"create"}"#)
        let put = #"{"action":"put","records":{"x' OR 1=1":"top-secret","test":"keep"}}"#
        _ = try await call(put)
        let backup = try await call(#"{"action":"backup"}"#)
        let restored = backup.replacingOccurrences(of: "{", with: "{\"action\":\"restore\",")
        let stored = try Data(contentsOf: folder.appendingPathComponent("notes.sealed"))
        XCTAssertNil(stored.range(of: Data("top-secret".utf8)))
        _ = try await call(#"{"action":"delete","key":"x' OR 1=1"}"#)
        let changed = try await call(#"{"action":"list"}"#)
        XCTAssertFalse(changed.contains("top-secret"))
        XCTAssertTrue(changed.contains("keep"))
        _ = try await call(restored)
        let result = try await call(#"{"action":"get","key":"x' OR 1=1"}"#, true)
        XCTAssertTrue(result.contains("top-secret"))
        for (json, readOnly, name) in [(put,true,"notes"), (restored,false,"other"), (put,false,"../dir"),
                                       (#"{"action":"put","records":{"":"bad"}}"#,false,"notes")] {
            do { _ = try await call(json, readOnly, name: name); XCTFail() } catch {}
        }
        try (stored + Data([1])).write(to: folder.appendingPathComponent("notes.sealed"))
        do { _ = try await call(#"{"action":"list"}"#); XCTFail() } catch {}
    }
}
