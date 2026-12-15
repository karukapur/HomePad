import XCTest
@testable import HomePadCore

final class ScriptTests: XCTestCase {
    @MainActor func testPython() async {
        let run = PythonRun()
        let done = expectation(description: "Python result")
        run.start("print(status['battery'] * 2)", snapshot: #"{"battery":42}"#) { state, output in
            XCTAssertEqual(output.trimmingCharacters(in: .whitespacesAndNewlines), "84")
            XCTAssertEqual(state, "Completed")
            done.fulfill()
        }
        await fulfillment(of: [done], timeout: 10)
        run.stop()
    }
}

extension ScriptTests {
    @MainActor func testTimeoutAndErrors() async {
        for (source, expected) in [("while True: pass", "Timed out"), ("print(1/0)", "Failed"),
                                   ("print('x'*12000)", "Completed")] {
            let run = PythonRun()
            let done = expectation(description: expected)
            run.start(source, snapshot: "{}") { state, output in
                XCTAssertEqual(state, expected)
                XCTAssertFalse(output.isEmpty)
                XCTAssertLessThan(output.count, 9401)
                done.fulfill()
            }
            await fulfillment(of: [done], timeout: 10)
            run.stop()
        }
    }

    @MainActor func testScriptAccess() async throws {
        let password = UUID().uuidString
        let server = DashboardService()
        let spec = Listener(ip: "127.0.0.1", port: UInt16.random(in: 30000...48000))!
        let device = Device(model: "Test", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
        try await server.start(spec, password: password) { device }
        var key = ""
        @MainActor func call(_ expected: Int, _ source: String = "date", language: String = "command",
                             minutes: Int = 0, origin: String? = nil) async throws {
            var req = URLRequest(url: URL(string: spec.url + "/api/scripts")!)
            req.httpMethod = "POST"
            req.setValue("Basic " + Data("admin:\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
            req.setValue(origin ?? spec.url, forHTTPHeaderField: "Origin")
            req.setValue(key, forHTTPHeaderField: "X-HomePad-Script-Key")
            req.httpBody = try JSONEncoder().encode(Scripts.Job(language: language, source: source, minutes: minutes))
            let (_, response) = try await URLSession.shared.data(for: req)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, expected)
        }
        try await call(423)
        server.enableScripts()
        try await call(403)
        key = try XCTUnwrap(server.scripts.code)
        try await call(403, origin: "http://example.org")
        try await call(400, minutes: -1)
        try await call(400, String(repeating: "a", count: 8193))
        try await call(200, "while True: pass", language: "python", minutes: 1)
        XCTAssertTrue(server.scripts.running)
        try await call(409)
        try await call(200, language: "stop")
        XCTAssertEqual(server.scripts.lastResult, "Stopped")
        XCTAssertEqual(server.scripts.interval, 0)
        server.scripts.disable()
        server.scripts.enable(lifetime: 0.3) { (device, 1) }
        try await call(403)
        key = try XCTUnwrap(server.scripts.code)
        try await call(200, minutes: 1)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNil(server.scripts.code)
        XCTAssertEqual(server.scripts.interval, 0)
        server.enableScripts()
        await server.stop()
        XCTAssertNil(server.scripts.code)
    }
}
