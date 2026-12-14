import XCTest
@testable import HomePadCore

final class NativeManagementTests: XCTestCase {
    @MainActor func testHostedActions() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let server = DashboardService(siteDirectory: root.appendingPathComponent("sites"))
        let store = try FileStore(directory: root)
        let content = Data("local test".utf8)
        server.enableFiles(store: store, readOnly: false)
        let grant = try XCTUnwrap(server.fileCode)
        _ = try await server.hosted(.add(content), path: "sample", grant: grant)
        let items = try await server.hosted(.list, path: "", grant: grant).0
        XCTAssertTrue(items.contains { $0.id == "sample" })
        let downloaded = try await server.hosted(.export, path: "sample", grant: grant).1
        XCTAssertEqual(downloaded, content)
        do { _ = try await server.hosted(.add(content), path: "sample", grant: grant); XCTFail() } catch FileIssue.conflict {}
        do { _ = try await server.hosted(.export, path: "../sample", grant: grant); XCTFail() } catch {}
        await server.disableFiles()
        server.enableFiles(store: store, readOnly: true)
        let read = try XCTUnwrap(server.fileCode)
        do { _ = try await server.hosted(.export, path: "sample", grant: grant); XCTFail() } catch FileIssue.unavailable {}
        do { _ = try await server.hosted(.remove, path: "sample", grant: read); XCTFail() } catch FileIssue.unavailable {}
        do { _ = try await server.hosted(.add(content), path: "other", grant: read); XCTFail() } catch FileIssue.unavailable {}
        await server.disableFiles()
        server.enableFiles(store: store, readOnly: false)
        _ = try await server.hosted(.remove, path: "sample", grant: XCTUnwrap(server.fileCode))
        await server.disableFiles()
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("sample").path))
    }
}
