import XCTest
import HomePadCore

final class ServerTests: XCTestCase {
    func testBindingPolicy() {
        for ip in ["0.0.0.0","8.8.8.8","172.32.1.1","10.2..1","10.0.1.01"] {
            XCTAssertNil(Listener(ip: ip, port: 8800))
        }
        XCTAssertNotNil(Listener(ip: "192.168.1.5", port: 8800))
        XCTAssertNil(Listener(ip: "10.0.0.1", port: 80))
    }

    @MainActor func testLiveDashboard() async throws {
        let server = DashboardService()
        let spec = Listener(ip: "127.0.0.1", port: UInt16.random(in: 30000...48000))!
        let password = UUID().uuidString
        let sample = { Device(model: "Fixture", system: "Test", thermal: "Nominal", battery: nil, charging: nil, storageFreeMb: nil) }
        let session = URLSession(configuration: .ephemeral)
        @Sendable func request(_ path: String, _ key: String? = "fixture", method: String = "GET") async throws -> (Int, Data) {
            var r = URLRequest(url: URL(string: spec.url + path)!, timeoutInterval: 3)
            r.httpMethod = method
            if let key { r.setValue("Basic " + Data("admin:\(key == "fixture" ? password : key)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization") }
            let (data, response) = try await session.data(for: r)
            return ((response as! HTTPURLResponse).statusCode, data)
        }
        try await server.start(spec, password: password, device: sample)
        try await server.start(spec, password: password, device: sample)
        XCTAssertEqual(server.logs.count, 1)
        for key in [nil, "bad"] {
            let result = try await request("/api/status", key)
            XCTAssertEqual(result.0, 401)
        }
        let home = try await request("/")
        XCTAssertTrue(String(decoding: home.1, as: UTF8.self).contains("renderOverview"))
        for path in ["/api/files", "/%2E%2E/secret", "/api/status?foo=1"] {
            let result = try await request(path)
            XCTAssertGreaterThanOrEqual(result.0, 400)
        }
        let write = try await request("/api/status", method: "POST")
        XCTAssertGreaterThanOrEqual(write.0, 400)
        try await withThrowingTaskGroup(of: Data.self) { group in
            for _ in 0..<16 { group.addTask { try await request("/api/overview").1 } }
            for try await data in group {
                let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
                XCTAssertEqual((json["status"] as? [String: Any])?["model"] as? String, "Fixture")
                XCTAssertFalse(String(decoding: data, as: UTF8.self).contains(password))
            }
        }
        await server.stop()
        XCTAssertNil(server.active)
        do { _ = try await request("/"); XCTFail("still listening") } catch {}
        try await server.start(spec, password: "admin", device: sample)
        let simple = try await request("/api/status", "admin")
        XCTAssertEqual(simple.0, 200)
        let old = try await request("/api/status", password)
        XCTAssertEqual(old.0, 401)
        XCTAssertEqual(server.active, spec)
        await server.stop()
    }
}
