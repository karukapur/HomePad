import XCTest
@testable import HomePadCore
import Security

final class SecureTests: XCTestCase {
    func testLimits() {
        var budget = LoginBudget()
        for _ in 0..<10 { XCTAssertTrue(budget.check(peer: "A", valid: false, now: 0)) }
        XCTAssertFalse(budget.check(peer: "A", valid: true, now: 59))
        XCTAssertTrue(budget.check(peer: "B", valid: true, now: 59))
        XCTAssertTrue(budget.check(peer: "A", valid: true, now: 60))
        XCTAssertNil(Listener(ip: "100.64.1.1", port: 8800))
        XCTAssertNil(Listener(ip: "100.64.1.1", port: 8800, allowedClient: "10.0.0.1", secure: true))
        XCTAssertEqual(Listener(ip: "100.64.1.1", port: 8800, allowedClient: "100.127.1.2", secure: true)?.url, "https://100.64.1.1:8800")
        XCTAssertFalse(Listener.isSharedAddress("100.128.0.1"))
    }

    #if os(macOS)
    @MainActor func testHTTPS() async throws {
        guard #available(macOS 15, *), let root = ProcessInfo.processInfo.environment["HP_TLS_TEST"] else {
            throw XCTSkip("Run scripts/test-https.sh on macOS 15+")
        }
        let p12 = try Data(contentsOf: URL(fileURLWithPath: root + "/test.p12"))
        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: "fixture", kSecImportToMemoryOnly as String: true] as CFDictionary
        XCTAssertEqual(SecPKCS12Import(p12 as CFData, options, &items), errSecSuccess)
        let records = try XCTUnwrap(items as? [[String: Any]])
        let identity = try XCTUnwrap(records.first?[kSecImportItemIdentity as String]) as! SecIdentity
        let spec = Listener(ip: "127.0.0.1", port: UInt16.random(in: 30000...48000), allowedClient: "127.0.0.1", secure: true)!
        let server = DashboardService()
        let password = UUID().uuidString
        try await server.start(spec, password: password, identity: identity) {
            Device(model: "Fixture", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
        }
        for (auth, status) in [(false, "401"), (true, "200")] {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
            process.arguments = ["-sS", "--noproxy", "*", "--max-time", "6", "--cacert", root + "/test.crt", "-o", "/dev/null", "-w", "%{http_code}", spec.url + "/api/status"] + (auth ? ["-u", "admin:" + password] : [])
            process.standardOutput = pipe
            try process.run()
            while process.isRunning { try await Task.sleep(for: .milliseconds(30)) }
            XCTAssertEqual(String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), status)
        }
        await server.stop()
    }
    #endif
}
