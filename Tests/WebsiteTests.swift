import XCTest
@testable import HomePadCore

final class WebsiteTests: XCTestCase {
    @MainActor func testIndependentSites() async throws {
        let password = UUID().uuidString
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let nas = base.appendingPathComponent("nas")
        let data = base.appendingPathComponent("sites")
        let demo = nas.appendingPathComponent("demo")
        try fm.createDirectory(at: demo.appendingPathComponent("assets"), withIntermediateDirectories: true)
        let index = demo.appendingPathComponent("index.html")
        try Data("original".utf8).write(to: index)
        try Data("secret".utf8).write(to: nas.appendingPathComponent("private.txt"))
        try Data("never".utf8).write(to: demo.appendingPathComponent(".env"))
        try Data("body {}".utf8).write(to: demo.appendingPathComponent("assets/style.css"))
        try fm.createSymbolicLink(at: demo.appendingPathComponent("link.txt"), withDestinationURL: nas.appendingPathComponent("private.txt"))
        let store = try FileStore(directory: nas)
        let endpoint = Listener(ip: "127.0.0.1", port: .random(in: 32000...45000))!
        let port = Int.random(in: 9000...9700)
        var dashboard = DashboardService(siteDirectory: data)
        let client = URLSession(configuration: .ephemeral)
        @MainActor func launch() async throws {
            try await dashboard.start(endpoint, password: password) {
                Device(model: "iPad", system: "Test", thermal: "Test", battery: nil, charging: nil, storageFreeMb: nil)
            }
            dashboard.enableFiles(store: store, readOnly: false)
        }
        @MainActor @discardableResult func api(_ action: String, _ expected: Int = 204, key: Bool = true,
                                              origin: String? = nil) async throws -> String {
            var r = URLRequest(url: URL(string: endpoint.url + "/api/deploys" + action)!)
            r.httpMethod = action.isEmpty ? "GET" : "POST"
            r.setValue("Basic " + Data("admin:\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
            r.setValue(origin ?? endpoint.url, forHTTPHeaderField: "Origin")
            if key { r.setValue(dashboard.fileCode, forHTTPHeaderField: "X-HomePad-Key") }
            r.setValue("remove", forHTTPHeaderField: "X-HomePad-Confirm")
            let (body,response) = try await client.data(for:r)
            XCTAssertEqual((response as! HTTPURLResponse).statusCode, expected, action)
            return String(decoding: body, as: UTF8.self)
        }
        @discardableResult func visit(_ n: Int, _ path: String, _ expected: Int = 200) async throws -> String {
            let url = URL(string: "http://127.0.0.1:\(n)/" + path)!
            let (body,response) = try await client.data(from:url)
            XCTAssertEqual((response as! HTTPURLResponse).statusCode,expected,path)
            return String(decoding: body, as: UTF8.self)
        }
        try await launch()
        let publish = "/publish?id=one&port=\(port)&path=demo"
        try await api(publish,403,key:false)
        try await api(publish,403,origin:"http://example.org")
        try await api("/publish?id=bad&port=8080&path=..",400)
        try await api(publish)
        try await api("/start?id=one")
        try await api(publish,409)
        try await api("/publish?id=two&port=\(port)&path=demo",409)
        try Data("updated".utf8).write(to:index)
        try await api("/publish?id=two&port=\(port+1)&spa=1&path=demo")
        try await api("/start?id=two")
        XCTAssertEqual(dashboard.runningSites,2)
        let initial = try await visit(port,"?token=do-not-log")
        XCTAssertEqual(initial,"original")
        let css = try await visit(port,"assets/style.css")
        XCTAssertEqual(css,"body {}")
        for path in [".env","link.txt","api/status","%2e%2e%2fprivate.txt","missing.js"] {
            try await visit(port,path,404)
        }
        let spa = try await visit(port+1,"profile/view")
        XCTAssertEqual(spa,"updated")
        try await visit(port+1,"missing.js",404)
        let listing = try await api("",200)
        XCTAssertTrue(listing.contains("404"))
        XCTAssertFalse(listing.contains("do-not-log"))
        XCTAssertFalse(listing.contains("profile/view"))
        XCTAssertFalse(listing.contains("private.txt"))
        try await api("/stop?id=one")
        XCTAssertEqual(dashboard.runningSites,1)
        try await visit(port+1,"")
        try await api(publish)
        try await api("/start?id=one")
        let updated = try await visit(port,"")
        XCTAssertEqual(updated,"updated")
        await dashboard.disableFiles()
        try await visit(port,"")
        try await api("/stop?id=one",403)
        await dashboard.stop()
        XCTAssertEqual(dashboard.runningSites,0)
        dashboard = DashboardService(siteDirectory: data)
        try await launch()
        let persisted = try await api("",200)
        XCTAssertTrue(persisted.contains("one"))
        XCTAssertFalse(persisted.contains("running"))
        try await api("/start?id=two")
        try await visit(port+1,"")
        await dashboard.stopWebsites()
        try await api("/remove?id=one")
        XCTAssertTrue(fm.fileExists(atPath:index.path))
        await dashboard.stop()
    }
}
