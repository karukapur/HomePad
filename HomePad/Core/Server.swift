import Combine
import Foundation
import FlyingFox
import FlyingSocks
import CryptoKit

public struct Device: Encodable {
    public let model: String, system: String, thermal: String
    public let battery: Int?, charging: Bool?, storageFreeMb: Int64?
    public init(model: String, system: String, thermal: String, battery: Int?, charging: Bool?, storageFreeMb: Int64?) {
        self.model = model
        self.system = system
        self.thermal = thermal
        self.battery = battery
        self.charging = charging
        self.storageFreeMb = storageFreeMb
    }
}

public struct Listener: Equatable {
    public let ip: String, port: UInt16
    public let allowedClient: String?
    public init?(ip: String, port: UInt16, allowedClient: String? = nil) {
        guard port >= 1024, Self.isPrivate(ip) else { return nil }
        if let allowedClient {
            guard Self.isPrivate(allowedClient),
                  ip == "127.0.0.1" || allowedClient != "127.0.0.1" else { return nil }
        }
        self.allowedClient = allowedClient
        self.ip = ip
        self.port = port
    }
    private static func isPrivate(_ ip: String) -> Bool {
        let a = ip.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard a.count == 4, a.map(String.init).joined(separator: ".") == ip else { return false }
        return a[0] == 10 || (a[0] == 192 && a[1] == 168) ||
              (a[0] == 172 && (16...31).contains(a[1])) || ip == "127.0.0.1"
    }
    public var url: String { "http://\(ip):\(port)" }
}

@MainActor public final class DashboardService: ObservableObject {
    public nonisolated static let username = "admin"
    public let id = "dashboard"
    public let name = "Dashboard"
    @Published public private(set) var desired: Listener?
    @Published public private(set) var active: Listener?
    @Published public private(set) var logs = [String]()
    private var started = 0.0
    private var server: HTTPServer?
    private var worker: Task<Void, Never>?
    private var generation = 0
    public var uptime: Int { active == nil ? 0 : Int(ProcessInfo.processInfo.systemUptime - started) }
    public let scripts = Scripts()
    private var deviceSample: (@MainActor () -> Device)?

    public func enableScripts() {
        guard active != nil, let deviceSample else { return }
        scripts.enable { [weak self] in (deviceSample(), self?.uptime ?? 0) }
    }

    private func scriptRequest(_ request: HTTPRequest, ticket: Int) async -> HTTPResponse {
        guard ticket == generation, let active else { return HTTPResponse(statusCode: .locked) }
        return await scripts.handle(request, origin: active.url)
    }

    private let sites: Websites
    public convenience init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.init(siteDirectory: base.appendingPathComponent("HomePad Websites", isDirectory: true))
    }

    init(siteDirectory: URL) {
        sites = Websites(base: siteDirectory)
        sites.onRunningChange = { [weak self] count in self?.runningSites = count }
    }

    @Published public private(set) var runningSites = 0
    public func stopWebsites() async {
        await sites.stopAll()
    }

    private func deploy(_ request: HTTPRequest, ticket: Int) async -> HTTPResponse {
        guard ticket == generation, let active else { return HTTPResponse(statusCode: .serviceUnavailable) }
        return await sites.handle(request, dashboard: active, share: share)
    }

    @Published public private(set) var fileCode: String?
    private var fileMode = "Off"
    private var share: FileShare?
    private var expiry: Task<Void, Never>?

    public func enableFiles(folder: URL? = nil) throws {
        guard active != nil, share == nil else { throw FileIssue.unavailable }
        let store = try folder.map { try FileStore(directory: $0, scoped: true) } ?? FileStore.local()
        enableFiles(store: store, readOnly: folder != nil)
    }

    func enableFiles(store: FileStore, readOnly: Bool) {
        let code = Data(SymmetricKey(size: .bits128).withUnsafeBytes { Array($0.prefix(9)) }).base64EncodedString()
        share = FileShare(store: store, readOnly: readOnly, code: code)
        fileMode = readOnly ? "Read only" : "Read and write"
        fileCode = code
        record("File sharing enabled for 30 minutes")
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1800)) } catch { return }
            await self?.disableFiles()
        }
    }

    public func disableFiles() async {
        expiry?.cancel()
        guard let previous = share else { return }
        share = nil
        fileMode = "Off"
        fileCode = nil
        record("File sharing disabled")
        await previous.revoke()
    }

    private func files(_ request: HTTPRequest, ticket: Int) async -> HTTPResponse {
        guard ticket == generation, let active, let share else { return HTTPResponse(statusCode: .locked) }
        let response = await share.handle(request, origin: active.url)
        if request.method != .GET, request.path != "/api/files/unplay", response.statusCode == .noContent { record("File change completed") }
        return response
    }

    private func record(_ message: String) {
        logs.insert(Date().formatted(date: .omitted, time: .standard) + "  " + message, at: 0)
        logs = Array(logs.prefix(80))
    }

    public func stop() async {
        generation += 1
        scripts.disable()
        deviceSample = nil
        desired = nil
        active = nil
        let previous = worker
        let listener = server
        server = nil
        worker = nil
        previous?.cancel()
        await stopWebsites()
        await disableFiles()
        await listener?.stop()
        await previous?.value
        if listener != nil { record("Listener stopped") }
    }

    public func start(_ spec: Listener, password: String, device: @escaping @MainActor () -> Device) async throws {
        guard password == Self.username || password.utf8.count >= 20 else { throw CocoaError(.fileReadNoPermission) }
        if desired == spec, server != nil { return }
        let ticket = generation + 1
        await stop()
        guard ticket == generation else { throw CancellationError() }
        let address = try sockaddr_in.inet(ip4: spec.ip, port: spec.port)
        let http = HTTPServer(config: .init(address: address, timeout: 1800, sharedRequestBufferSize: 65536, sharedRequestReplaySize: 0, logger: .disabled))
        let credential = "Basic " + Data("\(Self.username):\(password)".utf8).base64EncodedString()
        let digest = SHA256.hash(data: Data(credential.utf8))
        guard let resource = Bundle.module.url(forResource: "dashboard", withExtension: "html") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let html = try Data(contentsOf: resource)
        desired = spec
        server = http
        await http.appendRoute("*") { [weak self] request in
            // Trust the socket peer only. Forwarding headers are client-controlled.
            guard spec.accepts(request),
                  case let .ip4(peer, _) = request.remoteAddress,
                  spec.allowedClient == nil || spec.allowedClient == peer else { return HTTPResponse(statusCode: .forbidden) }
            let header = request.headers[.authorization] ?? ""
            guard header.utf8.count < 256, SHA256.hash(data: Data(header.utf8)) == digest else {
                return HTTPResponse(statusCode: .unauthorized, headers: [HTTPHeader("WWW-Authenticate"): "Basic realm=\"HomePad\""] as HTTPHeaders)
            }
            if request.path == "/api/scripts" {
                return await self?.scriptRequest(request, ticket: ticket) ?? HTTPResponse(statusCode: .serviceUnavailable)
            }
            if request.path == "/api/deploys" || request.path.hasPrefix("/api/deploys/") {
                return await self?.deploy(request, ticket: ticket) ?? HTTPResponse(statusCode: .serviceUnavailable)
            }
            if request.path.hasPrefix("/api/files/") {
                return await self?.files(request, ticket: ticket) ?? HTTPResponse(statusCode: .serviceUnavailable)
            }
            guard request.method == .GET, request.headers[.transferEncoding] == nil,
                  (request.headers[.contentLength] ?? "0") == "0", request.query.isEmpty else {
                return HTTPResponse(statusCode: .badRequest)
            }
            return try await self?.respond(request.path, html, device, ticket) ?? HTTPResponse(statusCode: .serviceUnavailable)
        }
        guard generation == ticket else { throw CancellationError() }
        worker = Task {
            do { try await http.run() }
            catch { if generation == ticket { record("Listener failed") } }
            if generation == ticket {
                scripts.disable()
                deviceSample = nil
                active = nil
                server = nil
                await stopWebsites()
                await disableFiles()
                record("Listener ended. Check Wi-Fi and port.")
            }
        }
        do {
            try await http.waitUntilListening(timeout: 3)
            guard generation == ticket, server != nil else { throw CancellationError() }
            started = ProcessInfo.processInfo.systemUptime
            deviceSample = device
            active = spec
            record("Dashboard listening on port \(spec.port)")
        } catch {
            if generation == ticket { await stop() }
            throw error
        }
    }

    private func respond(_ path: String, _ html: Data, _ sample: @MainActor () -> Device, _ ticket: Int) throws -> HTTPResponse {
        guard let active, ticket == generation else { return HTTPResponse(statusCode: .serviceUnavailable) }
        var headers: HTTPHeaders = [.contentType: "application/json", .cacheControl: "no-store",
            HTTPHeader("Content-Security-Policy"): "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; media-src 'self'; frame-ancestors 'none'; base-uri 'none'",
            HTTPHeader("X-Content-Type-Options"): "nosniff", HTTPHeader("Cross-Origin-Resource-Policy"): "same-origin"]
        if path == "/" {
            record("Dashboard opened")
            headers[.contentType] = "text/html; charset=utf-8"
            return HTTPResponse(statusCode: .ok, headers: headers, body: html)
        }
        var services = [["name": name, "state": "running", "id": id]] + sites.services()
        if scripts.code != nil {
            services.append(["name": "Scripts", "state": scripts.running ? "running" : scripts.interval > 0 ? "scheduled" : "ready", "id": "scripts"])
        }
        let data: Any
        switch path {
        case "/api/status", "/api/overview":
            var status = try JSONSerialization.jsonObject(with: JSONEncoder().encode(sample())) as! [String: Any]
            status["running"] = true
            status["uptime"] = uptime
            status["ips"] = [active.ip]
            status["metrics"] = ["cores": ProcessInfo.processInfo.processorCount]
            if path == "/api/status" { data = status }
            else {
                let capabilities: [String: Any] = [
                    "files": fileMode, "sites": runningSites, "interval": scripts.interval,
                    "scripts": scripts.code == nil ? "Off" : scripts.running ? "Running" : "Ready"
                ]
                data = ["status": status, "services": services, "logs": logs, "catalogue": capabilities] as [String: Any]
            }
        case "/api/services": data = services
        case "/api/logs": data = logs
        default: return HTTPResponse(statusCode: .notFound)
        }
        return HTTPResponse(statusCode: .ok, headers: headers, body: try JSONSerialization.data(withJSONObject: data))
    }
}
