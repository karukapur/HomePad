import CryptoKit
import XCTest
@testable import HomePadCore
import Security

final class SecureTests: XCTestCase {
    @MainActor func testIngress() {
        XCTAssertFalse(SecureGateway.admits(local: 12, total: 12, site: false))
        XCTAssertFalse(SecureGateway.admits(local: 4, total: 4, site: true))
        XCTAssertFalse(SecureGateway.admits(local: 0, total: 24, site: false))
        XCTAssertFalse(DashboardService.canInfer(headroom: 127 * 1048576))
        let get = "GET / HTTP/1.1\r\nHost: localhost\r\n"
        var budget = RequestBudget()
        for byte in ("PUT /api/files/upload?path=x HTTP/1.1\r\nContent-Length: 4\r\n\r\ndata" + get + "\r\n").utf8 {
            XCTAssertTrue(budget.accepts(Data([byte])))
        }
        for header in ["Content-Length: 720001", "Content-Length: 1\r\nContent-Length: 1",
                       "Transfer-Encoding: chunked", "X: " + String(repeating: "a", count: 16384)] {
            var invalid = RequestBudget()
            XCTAssertFalse(invalid.accepts(Data((get + header + "\r\n\r\n").utf8)))
        }
        var upload = RequestBudget()
        XCTAssertFalse(upload.accepts(Data("PUT /api/files/upload?path=x HTTP/1.1\r\nContent-Length: 4294967297\r\n\r\n".utf8)))
        var site = RequestBudget(site: true)
        XCTAssertFalse(site.accepts(Data((get + "Content-Length: 1\r\n\r\n").utf8)))
    }

    func testLimits() {
        var budget = LoginBudget()
        for _ in 0..<10 { XCTAssertTrue(budget.check(peer: "A", valid: false, now: 0)) }
        XCTAssertFalse(budget.check(peer: "A", valid: true, now: 59))
        XCTAssertTrue(budget.check(peer: "B", valid: true, now: 59))
        XCTAssertTrue(budget.check(peer: "A", valid: true, now: 60))
        XCTAssertNil(Listener(ip: "100.64.1.1", port: 8800))
        XCTAssertNil(Listener(ip: "100.64.1.1", port: 8800, allowedClient: "10.0.0.1", secure: true))
        XCTAssertEqual(Listener(ip: "100.64.1.1", port: 8800, allowedClient: "100.127.1.2", secure: true)?.url, "https://100.64.1.1:8800")
        for id in 0..<60 { XCTAssertTrue(budget.check(peer: String(id), valid: false, now: 61)) }
        XCTAssertFalse(budget.check(peer: "other", valid: true, now: 62))
        XCTAssertFalse(Listener.isSharedAddress("100.128.0.1"))
    }

    #if os(macOS)
    @MainActor private func soak(server: DashboardService, spec: Listener, password: String, identity: SecIdentity, seconds: Int) async throws {
        guard (10...86400).contains(seconds) else { throw URLError(.badURL) }
        let process = ProcessInfo.processInfo
        let start = process.systemUptime
        var calls = 0, cycles = 0, peakHeat = 0
        var samples = [UInt64]()
        let input = Data(#"{"inputs":{"x":7}}"#.utf8)
        repeat {
            if cycles > 0 {
                try await server.start(spec, password: password, identity: identity) {
                    Device(model: "Soak", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
                }
            }
            XCTAssertEqual(server.active, spec)
            await server.loadModel(cpuOnly: true)
            server.allowWorkerAccess()
            let worker = try Worker(endpoint: spec, fingerprint: server.certificateHash, password: XCTUnwrap(server.codes[.worker]))
            for _ in 0..<20 {
                let response = try await worker.send(input)
                let object = try JSONSerialization.jsonObject(with: response) as? [String: Any]
                XCTAssertNotNil(object?["result"])
                peakHeat = max(peakHeat, process.thermalState.rawValue)
                calls += 1
                try await Task.sleep(for: .milliseconds(200))
            }
            server.pressure()
            XCTAssertTrue(server.codes.isEmpty)
            if cycles % 5 == 0 {
                do { _ = try await worker.send(input); XCTFail("pressure left grant alive") } catch {}
            }
            cycles += 1
            var info = mach_task_basic_info()
            var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
            let status = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
                }
            }
            XCTAssertEqual(status, KERN_SUCCESS)
            samples.append(info.resident_size)
            if process.systemUptime - start >= Double(seconds) { break }
            await server.stop()
            XCTAssertNil(server.active)
            do { _ = try await worker.send(input); XCTFail("listener still reachable") } catch {}
        } while true
        let warm = samples[min(3, samples.count-1)]
        print("Soak seconds", process.systemUptime-start, "cycles", cycles, "requests", calls, "peak thermal", peakHeat,
              "RSS warm/peak/end", warm, samples.max()!, samples.last!)
        XCTAssertLessThan(samples.last!, warm + 64 * 1048576, "Investigate sustained RSS growth with Instruments")
    }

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
        XCTAssertThrowsError(try Worker.validate(identity, for: "192.168.1.5"))
        let server = DashboardService(siteDirectory: URL(fileURLWithPath: root + "/sites"))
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
        XCTAssertGreaterThanOrEqual(server.traffic.requests, 2)
        XCTAssertGreaterThan(server.traffic.received ?? 0, 0)
        XCTAssertGreaterThan(server.traffic.sent ?? 0, 0)
        let fixture = URL(fileURLWithPath: root + "/nas")
        let folder = fixture.appendingPathComponent("demo")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("public".utf8).write(to: folder.appendingPathComponent("index.html"))
        server.enableFiles(store: try FileStore(directory: fixture), readOnly: false)
        let sitePort = Int.random(in: 9200...9999)
        let siteURL = "https://127.0.0.1:\(sitePort)/"
        for path in ["publish?id=demo&path=demo&port=\(sitePort)", "start?id=demo", "visit"] {
            let curl = Process(), pipe = Pipe()
            curl.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
            let visit = path == "visit"
            curl.arguments = ["-fsS", "--noproxy", "*", "--max-time", "6", "--cacert", root + "/test.crt"]
                + (visit ? [siteURL] : ["-X", "POST", "-u", "admin:" + password, "-H", "Origin: " + spec.url,
                    "-H", "X-HomePad-Key: " + (server.fileCode ?? ""), spec.url + "/api/deploys/" + path])
            curl.standardOutput = pipe
            try curl.run()
            while curl.isRunning { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertEqual(curl.terminationStatus, 0)
            if visit { XCTAssertEqual(pipe.fileHandleForReading.readDataToEndOfFile(), Data("public".utf8)) }
        }
        await server.stopWebsites()
        await server.disableFiles()
        XCTAssertEqual(server.runningSites, 0)
        // Read complete TLS bodies even when the HTTP server closes immediately.
        for i in 0..<8 {
            let process = Process()
            let file = URL(fileURLWithPath: root + "/response")
            let page = i.isMultiple(of: 2)
            process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
            process.arguments = ["-fsS", "--noproxy", "*", "--max-time", "6", "--cacert", root + "/test.crt",
                                 "-H", "Connection: close", "-u", "admin:" + password, "-o", file.path,
                                 spec.url + (page ? "/" : "/api/overview")]
            try process.run()
            while process.isRunning { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertEqual(process.terminationStatus, 0)
            let body = try Data(contentsOf: file)
            if page {
                XCTAssertTrue(String(decoding: body.suffix(100), as: UTF8.self).contains("</html>"))
            } else {
                let data = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                XCTAssertNotNil(data?["catalogue"])
            }
        }
        @MainActor func post(_ feature: String, _ code: String, _ body: String, _ status: Int, origin: String? = nil, base: String? = nil) async throws {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
            process.arguments = ["-sS", "--noproxy", "*", "--max-time", "6", "--cacert", root + "/test.crt",
                "-o", "/dev/null", "-w", "%{http_code}", (base ?? spec.url) + "/api/v1/" + feature,
                "-u", "admin:" + password, "-H", "Origin: " + (origin ?? base ?? spec.url), "-H", "X-HomePad-Code: " + code, "-d", body]
            process.standardOutput = pipe
            try process.run()
            while process.isRunning { try await Task.sleep(for: .milliseconds(30)) }
            XCTAssertEqual(String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), String(status))
        }
        if let raw = ProcessInfo.processInfo.environment["HP_SOAK_SECONDS"], let seconds = Int(raw) {
            try await soak(server: server, spec: spec, password: password, identity: identity, seconds: seconds)
        }
        let untrusted = Process()
        untrusted.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        untrusted.arguments = ["-s", "--noproxy", "*", "--max-time", "5", spec.url]
        untrusted.standardOutput = FileHandle.nullDevice
        try untrusted.run()
        while untrusted.isRunning { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(untrusted.terminationStatus, 60)
        try await post("camera", "wrong", "{}", 423)
        let create = #"{"action":"create"}"#
        try await post("database", "wrong", create, 423)
        let key = Data(repeating: 1, count: 32)
        try server.enableDatabase(name: "sample", readOnly: false, key: key)
        let code = try XCTUnwrap(server.codes[.database])
        try await post("database", "wrong", create, 403)
        try await post("database", code, create, 403, origin: "https://other")
        try await post("database", code, create, 200)
        let backup = try await server.manage(.backup, grant: code)
        XCTAssertFalse(try XCTUnwrap(backup).isEmpty)
        _ = try await server.manage(.restore, grant: code, archive: backup)
        _ = try await server.manage(.schema, grant: code)
        try server.enableDatabase(name: "sample", readOnly: true, key: key)
        try await post("database", code, create, 403)
        let read = try XCTUnwrap(server.codes[.database])
        do { _ = try await server.manage(.restore, grant: read, archive: backup); XCTFail() } catch {}
        do { _ = try await server.manage(.schema, grant: code); XCTFail() } catch {}
        try await post("database", read, create, 403)
        try await post("database", read, #"{"action":"schema"}"#, 200)
        await server.loadModel(cpuOnly: true)
        let modelCode = try XCTUnwrap(server.codes[.predict])
        try await post("predict", modelCode, #"{"inputs":{"x":7}}"#, 200)
        server.allowWorkerAccess()
        let workerCode = try XCTUnwrap(server.codes[.worker])
        let coordinator = DashboardService()
        let control = Listener(ip: "127.0.0.1", port: UInt16.random(in: 49000...51000), allowedClient: "127.0.0.1", secure: true)!
        try await coordinator.start(control, password: password, identity: identity) {
            Device(model: "Coordinator", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
        }
        try await coordinator.connectWorker(ip: spec.ip, port: spec.port, hash: server.certificateHash, code: workerCode)
        let local = try XCTUnwrap(coordinator.codes[.node])
        try await post("node", local, #"{"inputs":{"x":7}}"#, 200, base: control.url)
        XCTAssertEqual(coordinator.lastWorker, spec.url + " · succeeded")
        let other = DashboardService(siteDirectory: URL(fileURLWithPath: root + "/second"))
        let otherSpec = Listener(ip: spec.ip, port: UInt16.random(in: 52000...55000), allowedClient: spec.ip, secure: true)!
        try await other.start(otherSpec, password: password, identity: identity) {
            Device(model: "Another worker", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
        }
        await other.loadModel(cpuOnly: true)
        other.allowWorkerAccess()
        let otherCode = try XCTUnwrap(other.codes[.worker])
        try await coordinator.connectWorker(ip: spec.ip, port: otherSpec.port, hash: other.certificateHash, code: otherCode)
        XCTAssertEqual(coordinator.workerCount, 2)
        let pool = try XCTUnwrap(coordinator.codes[.node])
        try await post("node", local, "{}", 403, base: control.url)
        for expected in [spec, otherSpec, spec] {
            try await post("node", pool, #"{"inputs":{"x":7}}"#, 200, base: control.url)
            XCTAssertEqual(coordinator.lastWorker, expected.url + " · succeeded")
        }
        await other.stop()
        try await post("node", pool, "{}", 502, base: control.url)
        try await post("node", pool, "{}", 200, base: control.url)
        coordinator.removeWorker(address: otherSpec.url)
        XCTAssertEqual(coordinator.workerAddresses, [spec.url])
        let remaining = try XCTUnwrap(coordinator.codes[.node])
        XCTAssertNotEqual(remaining, pool)
        coordinator.removeWorker(address: otherSpec.url)
        XCTAssertEqual(remaining, coordinator.codes[.node])
        try await post("node", pool, "{}", 403, base: control.url)
        try await post("node", remaining, #"{"inputs":{"x":7}}"#, 200, base: control.url)
        XCTAssertEqual(coordinator.lastWorker, spec.url + " · succeeded")
        let peer = WorkerTestPeer(server: server, spec: spec, code: workerCode)
        try await peer.exercise()
        try await post("node", remaining, "{}", 502, base: control.url)
        coordinator.removeWorker(address: spec.url)
        XCTAssertTrue(coordinator.workerAddresses.isEmpty)
        XCTAssertNil(coordinator.codes[.node])
        try await post("node", remaining, "{}", 423, base: control.url)
        await coordinator.stop()
        XCTAssertNil(coordinator.codes[.node])
        server.disable(.predict)
        XCTAssertNil(server.codes[.worker])
        try await post("predict", modelCode, "{}", 423)
        try await post("database/stop", "wrong", "{}", 403)
        try await post("database/stop", read, "{}", 200)
        XCTAssertNil(server.codes[.database])
        try server.enableDatabase(name: "sample", readOnly: true, key: key)
        #if canImport(llama)
        if let path = ProcessInfo.processInfo.environment["HP_GGUF"] {
            let url = URL(fileURLWithPath: path)
            let hash = SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
            await server.loadGGUF(url: url, sha256: hash, context: 512, cpuOnly: true)
            let grant = try XCTUnwrap(server.codes[.generate])
            for streaming in [nil, false, true] as [Bool?] {
                let process = Process(), pipe = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                var args = ["-fsS", "--noproxy", "*", "--max-time", "10", "--cacert", root + "/test.crt",
                            "-u", "admin:" + password, "-H", "Origin: " + spec.url, "-H", "X-HomePad-Code: " + grant]
                if let streaming {
                    args += [spec.url + "/v1/completions", "-d", #"{"model":"local-gguf","prompt":"hello","max_tokens":8,"stream":\#(streaming)}"#]
                } else { args.append(spec.url + "/v1/models") }
                process.arguments = args
                process.standardOutput = pipe
                try process.run()
                while process.isRunning { try await Task.sleep(for: .milliseconds(30)) }
                let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                XCTAssertEqual(process.terminationStatus, 0)
                XCTAssertTrue(output.contains("local-gguf"))
                if streaming != nil { XCTAssertTrue(output.contains("completion_tokens")) }
                XCTAssertEqual(output.contains("data: [DONE]"), streaming == true)
            }
            try await post("generate/stop", grant, "{}", 200)
            try await post("generate", grant, "{}", 423)
        }
        #endif
        server.pressure()
        try await post("database", read, create, 423)
        await server.stop()
        let short = DashboardService(siteDirectory: URL(fileURLWithPath: root + "/expiry"), grantLifetime: .milliseconds(150))
        try await short.start(spec, password: password, identity: identity) {
            Device(model: "Temporary", system: "", thermal: "", battery: nil, charging: nil, storageFreeMb: nil)
        }
        try short.enableDatabase(name: "sample", readOnly: true, key: key)
        let expired = try XCTUnwrap(short.codes[.database])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertNil(short.codes[.database])
        try await post("database", expired, "{}", 423)
        await short.stop()
    }
    #endif
}

#if os(macOS)
@MainActor private struct WorkerTestPeer {
    let server: DashboardService
    let spec: Listener
    let code: String
    func exercise() async throws {
        let wrong = try Worker(endpoint: spec, fingerprint: String(repeating: "0", count: 64), password: code)
        do { _ = try await wrong.send(Data("{}".utf8)); XCTFail() } catch {}
        let peer = try Worker(endpoint: spec, fingerprint: server.certificateHash, password: code)
        let data = try await peer.send(Data(#"{"inputs":{"x":7}}"#.utf8))
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let result = try XCTUnwrap(json["result"] as? [String: Any])
        let outputs = try XCTUnwrap(result["outputs"] as? [String: Double])
        XCTAssertEqual(try XCTUnwrap(outputs["y"]), 15, accuracy: 0.1)
        server.disable(.worker)
        do { _ = try await peer.send(Data("{}".utf8)); XCTFail() } catch {}
    }
}
#endif
