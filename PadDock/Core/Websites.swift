import Foundation
import Security
import FlyingFox
import FlyingSocks

struct Website: Codable, Sendable {
    let id: String
    let port: UInt16
    let spa: Bool
    let version: UUID
    let count: Int
    let bytes: Int

    static let types = [
        "html":"text/html; charset=utf-8", "htm":"text/html; charset=utf-8", "css":"text/css",
        "js":"text/javascript", "mjs":"text/javascript", "json":"application/json",
        "svg":"image/svg+xml", "jpg":"image/jpeg", "jpeg":"image/jpeg", "webp":"image/webp",
        "png":"image/png", "ico":"image/x-icon", "gif":"image/gif", "avif":"image/avif",
        "woff":"font/woff", "woff2":"font/woff2", "ttf":"font/ttf", "otf":"font/otf",
        "txt":"text/plain", "xml":"application/xml", "webmanifest":"application/manifest+json",
        "pdf":"application/pdf", "wasm":"application/wasm", "mp4":"video/mp4", "mp3":"audio/mpeg"
    ]

    static func response(_ request: HTTPRequest, at root: URL, endpoint: Listener, spa: Bool) async throws -> HTTPResponse {
        guard endpoint.accepts(request) else { return HTTPResponse(statusCode: .forbidden) }
        guard request.method == .GET || request.method == .HEAD else {
            return HTTPResponse(statusCode: .methodNotAllowed)
        }
        guard request.headers[.transferEncoding] == nil, (request.headers[.contentLength] ?? "0") == "0",
              let path = request.target.path().removingPercentEncoding, path.hasPrefix("/"),
              path.utf8.count <= 2048 else { return HTTPResponse(statusCode: .badRequest) }
        let parts = path.components(separatedBy: "/").filter { !$0.isEmpty }
        guard parts.count <= 32, parts.allSatisfy(FileStore.valid) else {
            return HTTPResponse(statusCode: .notFound)
        }
        var file = parts.reduce(root) { $0.appendingPathComponent($1) }
        var directory: ObjCBool = false
        if FileManager.default.fileExists(atPath: file.path, isDirectory: &directory) {
            if directory.boolValue {
                if !path.hasSuffix("/") {
                    var redirect = HTTPResponse(statusCode: .movedPermanently)
                    redirect.headers[HTTPHeader("Location")] = endpoint.url + request.target.path() + "/"
                    return redirect
                }
                file.appendPathComponent("index.html")
            } else if path.hasSuffix("/") { return HTTPResponse(statusCode: .notFound) }
        } else if spa && file.pathExtension.isEmpty {
            file = root.appendingPathComponent("index.html")
        } else { return HTTPResponse(statusCode: .notFound) }

        guard let type = types[file.pathExtension.lowercased()] else { return HTTPResponse(statusCode: .notFound) }
        var input = request
        input.headers[.range] = nil
        var response = try await FileHTTPHandler(path: file, contentType: type).handleRequest(input)
        response.headers[.acceptRanges] = "none"
        response.headers[.cacheControl] = "no-store"
        response.headers[HTTPHeader("X-Content-Type-Options")] = "nosniff"
        response.headers[HTTPHeader("Referrer-Policy")] = "no-referrer"
        response.headers[HTTPHeader("Content-Security-Policy")] = "base-uri 'self'; frame-ancestors 'none'; object-src 'none'"
        return response
    }
}

extension Listener {
    func accepts(_ request: HTTPRequest) -> Bool {
        guard case let .ip4(peer, _) = request.remoteAddress else { return false }
        return (secure ? peer == allowedClient : Listener(ip: peer, port: port) != nil) && request.headers[.host] == "\(ip):\(port)"
    }
}

@MainActor final class Websites {
    var identity: SecIdentity?
    private final class Running {
        var gateway: SecureGateway?
        let http: HTTPServer
        var worker: Task<Void, Never>?
        var ready = false
        init(_ http: HTTPServer) { self.http = http }
    }
    private var listeners = [String: Running]()
    var onRunningChange: ((Int) -> Void)?
    private func reportRunning() {
        onRunningChange?(listeners.values.filter { $0.ready }.count)
    }
    private var configs = [Website]()
    private var events = [String: [String]]()
    private var changing = false
    private var epoch = 0
    private let base: URL
    private var manifest: URL { base.appendingPathComponent("sites.json") }

    init(base: URL) {
        self.base = base
        if let data = try? Data(contentsOf: manifest), let saved = try? JSONDecoder().decode([Website].self, from: data) {
            configs = saved
        }
    }

    private func log(_ id: String, _ text: String) {
        events[id] = [Date().formatted(date: .omitted, time: .standard) + "  " + text] + (events[id] ?? []).prefix(39)
    }

    func services() -> [[String: String]] {
        configs.map { ["name": $0.id, "state": state($0.id), "id": "site-" + $0.id] }
    }

    private func state(_ id: String) -> String {
        listeners[id].map { $0.ready ? "running" : "starting" } ?? "stopped"
    }

    private func listing() -> [[String: Any]] {
        configs.map { config in
            let id = config.id
            return ["id": id, "port": Int(config.port), "spa": config.spa, "state": state(id),
                    "count": config.count, "bytes": config.bytes, "logs": events[id] ?? []]
        }
    }

    private func root(_ version: UUID) -> URL {
        base.appendingPathComponent(version.uuidString, isDirectory: true)
    }

    private func save(_ updated: [Website]) throws {
        try JSONEncoder().encode(updated).write(to: manifest, options: .atomic)
        configs = updated
    }

    private func stop(_ id: String) async {
        guard let run = listeners.removeValue(forKey: id) else { return }
        reportRunning()
        run.gateway?.stop()
        run.worker?.cancel()
        await run.http.stop()
        await run.worker?.value
        log(id, "Stopped")
    }

    func stopAll() async {
        epoch += 1
        for id in Array(listeners.keys) { await stop(id) }
    }

    private func start(_ site: Website, dashboard: Listener) async throws {
        let id = site.id
        guard listeners[id] == nil, let endpoint = Listener(ip: dashboard.ip, port: site.port, allowedClient: dashboard.allowedClient, secure: dashboard.secure) else { throw FileIssue.conflict }
        let folder = root(site.version)
        guard FileManager.default.fileExists(atPath: folder.appendingPathComponent("index.html").path) else { throw FileIssue.missing }
        let relay: SecureGateway?
        let http: HTTPServer
        if endpoint.secure {
            guard let identity else { throw FileIssue.unavailable }
            let gateway = try SecureGateway(spec: endpoint, identity: identity, site: true)
            relay = gateway
            http = HTTPServer(config: .init(address: sockaddr_un.unix(path: gateway.path),
                                            timeout: 10, sharedRequestReplaySize: 0, logger: .disabled))
        } else {
            relay = nil
            http = HTTPServer(config: .init(address: try sockaddr_in.inet(ip4: endpoint.ip, port: site.port),
                                            timeout: 10, sharedRequestReplaySize: 0, logger: .disabled))
        }
        let run = Running(http)
        run.gateway = relay
        listeners[id] = run
        await http.appendRoute("*") { [weak self] request in
            var request = request
            if endpoint.secure, let peer = endpoint.allowedClient { request.remoteAddress = .ip4(peer, port: 0) }
            let response = try await Website.response(request, at: folder, endpoint: endpoint, spa: site.spa)
            let method = request.method == .HEAD ? "HEAD" : request.method == .GET ? "GET" : "Other"
            await self?.log(id, "\(method) · \(response.statusCode.code)")
            return response
        }
        guard listeners[id] === run else { throw CancellationError() }
        run.worker = Task { [weak self, weak run] in
            // Both bind failure and unexpected termination clear observed state.
            try? await http.run()
            if let run, self?.listeners[id] === run {
                run.gateway?.stop()
                self?.listeners[id] = nil
                self?.reportRunning()
                self?.log(id, "Listener ended. Check port and Wi-Fi.")
            }
        }
        do {
            try await http.waitUntilListening(timeout: 3)
            guard listeners[id] === run else { throw CancellationError() }
            try await relay?.start { [weak self, weak run] in
                Task { @MainActor in
                    if let run, self?.listeners[id] === run { await self?.stop(id) }
                }
            }
            guard listeners[id] === run else { throw CancellationError() }
            run.ready = true
            reportRunning()
            log(id, "Listening on port \(site.port)")
        } catch {
            if listeners[id] === run { await stop(id) }
            throw FileIssue.conflict
        }
    }

    func handle(_ request: HTTPRequest, dashboard: Listener, share: FileShare?) async -> HTTPResponse {
        func reply(_ status: HTTPStatusCode) -> HTTPResponse {
            var response = HTTPResponse(statusCode: status)
            response.headers[.cacheControl] = "no-store"
            return response
        }
        guard !Listener.isSharedAddress(dashboard.ip) else { return reply(.forbidden) }
        let current = epoch
        guard request.headers[.transferEncoding] == nil, (request.headers[.contentLength] ?? "0") == "0" else {
            return reply(.badRequest)
        }
        if request.path == "/api/deploys", request.method == .GET {
            var response = reply(.ok)
            response.headers[.contentType] = "application/json"
            response.payload = .httpBody(HTTPBodySequence(data: (try? JSONSerialization.data(withJSONObject: listing())) ?? Data()))
            return response
        }
        guard request.method == .POST, request.headers[HTTPHeader("Origin")] == dashboard.url,
              let share, await share.permitsDeployment(request), current == epoch else { return reply(.forbidden) }
        guard !changing else { return reply(.conflict) }
        changing = true
        defer { changing = false }
        guard let id = request.query["id"], (1...40).contains(id.utf8.count), !id.hasPrefix("-"),
              id.utf8.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }) else { return reply(.badRequest) }
        let existing = configs.first { $0.id == id }
        do {
            switch request.path {
            case "/api/deploys/publish":
                guard let path = request.query["path"], !path.isEmpty, let port = UInt16(request.query["port"] ?? ""),
                      (8000...9999).contains(port), port != dashboard.port else { return reply(.badRequest) }
                guard listeners[id] == nil, !configs.contains(where: { $0.port == port && $0.id != id }),
                      existing != nil || configs.count < 12 else { return reply(.conflict) }
                let version = UUID()
                let destination = root(version)
                try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
                do {
                    let (count, bytes) = try await share.snapshot(path, to: destination)
                    guard await share.available, current == epoch else { throw FileIssue.unavailable }
                    let site = Website(id: id, port: port, spa: request.query["spa"] == "1", version: version, count: count, bytes: bytes)
                    try save(configs.filter { $0.id != id } + [site])
                    log(id, "Deployed \(count) files")
                } catch {
                    try? FileManager.default.removeItem(at: destination)
                    throw error
                }
                if let existing { try? FileManager.default.removeItem(at: root(existing.version)) }
            case "/api/deploys/start":
                guard let existing, existing.port != dashboard.port else { return reply(.conflict) }
                try await start(existing, dashboard: dashboard)
            case "/api/deploys/stop":
                guard existing != nil else { return reply(.notFound) }
                await stop(id)
            case "/api/deploys/remove":
                guard let existing, listeners[id] == nil, request.headers[HTTPHeader("X-HomePad-Confirm")] == "remove" else { return reply(.conflict) }
                try save(configs.filter { $0.id != id })
                try? FileManager.default.removeItem(at: root(existing.version))
                events[id] = nil
            default: return reply(.notFound)
            }
            return reply(.noContent)
        } catch FileIssue.conflict { return reply(.conflict) }
        catch FileIssue.missing { return reply(.notFound) }
        catch FileIssue.oversized { return reply(.payloadTooLarge) }
        catch FileIssue.invalid { return reply(.badRequest) }
        catch FileIssue.capacity { return reply(HTTPStatusCode(507, phrase: "Insufficient Storage")) }
        catch { return reply(.internalServerError) }
    }
}
