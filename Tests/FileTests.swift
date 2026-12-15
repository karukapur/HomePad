import XCTest
@testable import HomePadCore

final class FileTests: XCTestCase {
    @MainActor func testFileAPI() async throws {
        let password = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try FileStore(directory: root)
        let server = DashboardService(siteDirectory: root.appendingPathComponent(".sites"))
        let spec = Listener(ip: "127.0.0.1", port: UInt16.random(in: 30000...48000))!
        try await server.start(spec, password: password) {
            Device(model: "Test", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
        }
        let session = URLSession(configuration: .ephemeral)
        var code = ""
        @MainActor @discardableResult func call(_ route: String, _ expected: Int, _ body: Data? = nil,
                                               origin: String? = nil, confirm: Bool = false) async throws -> Data {
            var request = URLRequest(url: URL(string: spec.url + "/api/files/" + route)!, timeoutInterval: 20)
            request.httpMethod = body != nil ? "PUT" : route.hasPrefix("list") || route.hasPrefix("download") ? "GET" : "POST"
            request.httpBody = body
            request.setValue("Basic " + Data("admin:\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
            request.setValue(origin ?? spec.url, forHTTPHeaderField: "Origin")
            request.setValue(code, forHTTPHeaderField: "X-HomePad-Key")
            if confirm { request.setValue("delete", forHTTPHeaderField: "X-HomePad-Confirm") }
            let (bytes, response) = try await session.data(for: request)
            XCTAssertEqual((response as! HTTPURLResponse).statusCode, expected, route)
            return bytes
        }
        try await call("list", 423)
        server.enableFiles(store: store, readOnly: false)
        try await call("list", 403)
        code = try XCTUnwrap(server.fileCode)
        #if os(macOS)
        if ProcessInfo.processInfo.environment["HOMEPAD_BROWSER_TEST"] == "1" {
            let runner = Process()
            runner.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            runner.arguments = ["node", "scripts/files-browser.cjs"]
            var env = ProcessInfo.processInfo.environment
            env["HOMEPAD_FIXTURE_PASSWORD"] = password
            env["HOMEPAD_FIXTURE_URL"] = spec.url
            env["HOMEPAD_FIXTURE_CODE"] = code
            server.enableScripts()
            env["HOMEPAD_SCRIPT_CODE"] = server.scripts.code
            runner.environment = env
            try runner.run()
            while runner.isRunning { try await Task.sleep(for: .milliseconds(100)) }
            XCTAssertEqual(runner.terminationStatus, 0)
        }
        #endif
        try await call("mkdir?path=folder", 403, origin: "http://example.org")
        try await call("mkdir?path=folder", 204)
        try await call("mkdir?path=folder", 409)
        try await call("list?path=..%2Ftest", 400)
        try await call("mkdir?path=.hidden", 400)
        try await call("mkdir?path=test%00name", 400)
        try await call("upload?path=empty", 204, Data())
        try await call("rename?path=empty&name=..%2Foutside", 400)
        try await call("rename?path=empty&name=folder", 409)
        try await call("delete?path=empty", 204, confirm: true)
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("escape"), withDestinationURL: root.deletingLastPathComponent())
        try await call("list?path=escape", 404)
        try await call("upload?path=escape%2Foutside", 404, Data([1]))
        let data = Data(repeating: 37, count: 16 * 1024 * 1024 + 3)
        try await call("upload?path=folder%2Fbig%20file", 204, data)
        try await call("upload?path=folder%2Fbig%20file", 409, Data())
        let listing = try await call("list?path=folder", 200)
        XCTAssertTrue(String(decoding: listing, as: UTF8.self).contains("big file"))
        try await call("rename?path=folder%2Fbig%20file&name=demo", 204)
        let ticket = try await call("ticket?path=folder%2Fdemo", 200)
        let key = try XCTUnwrap(JSONDecoder().decode([String:String].self, from: ticket)["ticket"])
        let received = try await call("download?ticket=" + key, 200)
        XCTAssertEqual(received, data)
        try await call("download?ticket=" + key, 403)
        try await call("delete?path=folder", 409, confirm: true)
        try await call("delete?path=folder%2Fdemo", 403)
        try await call("delete?path=folder%2Fdemo", 204, confirm: true)
        try await call("delete?path=folder", 204, confirm: true)
        await server.disableFiles()
        try await call("list", 423)
        server.enableFiles(store: store, readOnly: true)
        try await call("list", 403)
        code = try XCTUnwrap(server.fileCode)
        try await call("list", 200)
        try await call("mkdir?path=blocked", 403)
        let clip = root.appendingPathComponent("clip.mp4")
        let content = Data((0...255).map(UInt8.init))
        try content.write(to: clip)
        try await call("play?path=clip.mp4", 403, origin: "http://example.org")
        try await call("play?path=escape%2Fclip.mp4", 404)
        let grant = try await call("play?path=clip.mp4", 200)
        let token = try XCTUnwrap(JSONDecoder().decode([String:String].self, from: grant)["ticket"])
        try await call("download?ticket=" + token, 403)
        try await call("stream?ticket=unknown", 403)
        try Data([0]).write(to: clip, options: .atomic)
        @MainActor func readRange(_ range: String, _ expected: Int, _ bytes: Data = Data()) async throws {
            var req = URLRequest(url: URL(string: spec.url + "/api/files/stream?ticket=" + token)!)
            req.setValue("Basic " + Data("admin:\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
            req.setValue(range, forHTTPHeaderField: "Range")
            let (data,response) = try await session.data(for: req)
            let http = response as! HTTPURLResponse
            XCTAssertEqual(http.statusCode, expected)
            XCTAssertEqual(data, bytes)
            if expected == 206 {
                XCTAssertEqual(http.value(forHTTPHeaderField: "Content-Type"), "video/mp4")
                XCTAssertEqual(http.value(forHTTPHeaderField: "Content-Range"), "bytes \(bytes.first!)-\(bytes.last!)/256")
            }
        }
        try await readRange("bytes=0-1", 206, content.prefix(2))
        try await readRange("bytes=248-", 206, content.suffix(8))
        try await readRange("bytes=-5", 206, content.suffix(5))
        try await readRange("bytes=250-999", 206, content.suffix(6))
        for invalid in ["bytes=256-", "bytes=3-2", "bytes=0-2,4-6", "bytes=-0", "bytes=9999999999999999999999-"] {
            try await readRange(invalid, 416)
        }
        await server.disableFiles()
        try await readRange("bytes=0-1", 423)
        await server.stop()
        XCTAssertNil(server.fileCode)
    }
}
