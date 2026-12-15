import Combine
import AVFoundation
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
    public let secure: Bool
    public static func isSharedAddress(_ ip: String) -> Bool {
        let a = ip.split(separator: ".").compactMap { UInt8($0) }
        return a.count == 4 && a.map(String.init).joined(separator: ".") == ip &&
            a[0] == 100 && (64...127).contains(a[1])
    }
    public init?(ip: String, port: UInt16, allowedClient: String? = nil, secure: Bool = false) {
        guard port >= 1024, secure ? allowedClient != nil : ip == "127.0.0.1" else { return nil }
        self.secure = secure
        if secure && Self.isSharedAddress(ip) {
            guard let allowedClient, Self.isSharedAddress(allowedClient), ip != allowedClient else { return nil }
        } else {
            guard Self.isPrivate(ip) else { return nil }
            if let allowedClient {
                guard Self.isPrivate(allowedClient),
                      ip == "127.0.0.1" || allowedClient != "127.0.0.1" else { return nil }
            }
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
    public var url: String { (secure ? "https" : "http") + "://\(ip):\(port)" }
}

@MainActor public final class DashboardService: ObservableObject {
    public nonisolated static let username = "admin"
    public let id = "dashboard"
    public let name = "Dashboard"
    @Published public private(set) var desired: Listener?
    @Published public private(set) var active: Listener?
    @Published public private(set) var logs = [String]()
    private var requests = 0
    private var inferences = 0
    public var traffic: Traffic {
        Traffic(requests: requests, inferences: inferences, connections: gateway?.count,
                received: gateway?.received, sent: gateway?.sent)
    }
    public var inferenceActive: Bool { prediction != nil || generating }
    public var dispatching: Bool { remoteJob != nil }
    public var preview: Data? {
        guard codes[.camera] != nil, let frame, ProcessInfo.processInfo.systemUptime - frame.captured < 3 else { return nil }
        return frame.jpeg
    }
    private func countRequest(_ ticket: Int) {
        if generation == ticket { requests += 1 }
    }
    private var gateway: SecureGateway?
    private var loginDigest: SHA256.Digest?
    private let grantLifetime: Duration
    private var budget = LoginBudget()
    private var lastAuthEvent = -60.0
    private func permit(_ peer: String, valid: Bool) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        let permitted = budget.check(peer: peer, valid: valid, now: now)
        if (!valid || !permitted) && now - lastAuthEvent >= 10 {
            record(permitted ? "Authentication failed" : "Login rate limited")
            lastAuthEvent = now
        }
        return permitted
    }
    @Published public private(set) var guestState = LinuxGuest.available ? "Idle" : ""
    public func runGuestCheck() async {
        #if canImport(HomePadLinux) && os(iOS) && !targetEnvironment(simulator)
        guard active?.secure == true, guestState == "Idle",
              ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else { return }
        guestState = "Running"
        guestState = await LinuxGuest.run()
        record("Linux diagnostic · " + guestState)
        #endif
    }

    public func pressure() {
        for feature in Feature.allCases { disable(feature) }
        scripts.stop()
        let id = sshID
        Task { if sshID == id { await stopSSH() } }
        record("Memory pressure · stopped jobs and private services")
    }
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

    public enum Feature: String, CaseIterable {
        case database, camera, predict, worker, node, generate
        var label: String {
            switch self {
            case .generate: return "Local GGUF"
            case .worker: return "Inference worker"
            case .node: return "Remote inference"
            case .predict: return "Core ML"
            case .camera: return "Camera"
            case .database: return "SQLite"
            }
        }
    }
    @Published public private(set) var certificateHash = ""
    public var workerAddresses: [String] { nodes.map { $0.endpoint.url } }
    public var nodeAddress: String { workerAddresses.joined(separator: ", ") }
    @Published public private(set) var lastWorker = ""
    public var workerCount: Int { nodes.count }
    @Published private var nodes: [Worker] = []
    private var poolDigest: String?
    private var poolRevision = UUID()
    private var cursor = 0
    private var remoteJob: Task<Data, Error>?

    public func allowWorkerAccess() {
        guard active?.secure == true, inference != nil else { return }
        disable(.worker)
        grant(.worker)
    }

    public func connectWorker(ip: String, port: UInt16, hash: String, code: String) async throws {
        guard let active, active.secure, let endpoint = Listener(ip: ip, port: port, allowedClient: active.ip, secure: true),
              endpoint.url != active.url, nodes.count < 4, !nodes.contains(where: { $0.endpoint.url == endpoint.url }) else { throw URLError(.badURL) }
        let ticket = generation
        let worker = try Worker(endpoint: endpoint, fingerprint: hash, password: code)
        let revision = poolRevision
        let response = try await worker.send(Data("{}".utf8))
        guard generation == ticket, revision == poolRevision, remoteJob == nil, !Task.isCancelled else { throw CancellationError() }
        guard let json = try JSONSerialization.jsonObject(with: response) as? [String: Any],
              let result = json["result"] as? [String: Any], let digest = result["sha256"] as? String,
              digest.count == 64, digest.allSatisfy(\.isHexDigit),
              poolDigest == nil || poolDigest == digest else { throw URLError(.cannotParseResponse) }
        nodes.append(worker)
        poolDigest = digest
        refreshMembership()
    }

    public func removeWorker(address: String) {
        guard let index = nodes.firstIndex(where: { $0.endpoint.url == address }) else { return }
        if nodes.count == 1 {
            disable(.node)
            return
        }
        remoteJob?.cancel()
        nodes.remove(at: index)
        refreshMembership()
    }

    private func refreshMembership() {
        poolRevision = UUID()
        cursor = 0
        lastWorker = ""
        grant(.node)
    }

    private func authenticateWorker(_ header: String, ticket: Int) -> Bool {
        guard generation == ticket, active?.secure == true, let code = codes[.worker] else { return false }
        let expected = "Basic " + Data("worker:\(code)".utf8).base64EncodedString()
        return header.utf8.count < 256 && SHA256.hash(data: Data(header.utf8)) == SHA256.hash(data: Data(expected.utf8))
    }

    private var ssh: RestrictedSSH?
    private var sshExpiry: Task<Void, Never>?
    private var sshID = UUID()
    @Published public private(set) var sshPort: UInt16?
    @Published public private(set) var hostFingerprint = ""

    @Published public private(set) var sftpMode = "Off"
    public func startSSH(port: UInt16, authorizedKey: String, hostKey: Data, commands: Bool, files: Bool, writable: Bool) async throws {
        guard let active, let peer = active.allowedClient, active.secure, port >= 1024,
              port != active.port, ssh == nil, commands || files else { throw RestrictedSSH.Failure.denied }
        var storage: FileStore?
        if files {
            let manager = FileManager.default
            let base = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let root = base.appendingPathComponent("HomePad SFTP")
            try manager.createDirectory(at: root, withIntermediateDirectories: true)
            storage = try FileStore(directory: root)
        }
        let id = sshID
        let service = try RestrictedSSH(key: hostKey, authorizedLine: authorizedKey.trimmingCharacters(in: .whitespacesAndNewlines),
                                        peer: peer, storage: storage, writable: writable, commands: commands, event: { [weak self] event in
            Task { @MainActor in
                if self?.sshID == id { self?.record(event) }
            }
        }) { [weak self] command in
            await self?.utility(command, id: id)
        }
        ssh = service
        do { try await service.start(ip: active.ip, port: port) }
        catch {
            if ssh === service { await stopSSH() }
            throw error
        }
        guard ssh === service else { await service.stop(); throw CancellationError() }
        sftpMode = files ? (writable ? "Read and write" : "Read only") : "Off"
        sshPort = port
        hostFingerprint = service.fingerprint
        record("Restricted SSH started")
        sshExpiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1800)) } catch { return }
            if self?.sshID == id { await self?.stopSSH() }
        }
    }

    private func utility(_ command: String, id: UUID) -> String? {
        guard sshID == id, sshPort != nil, let deviceSample else { return nil }
        return Scripts.utility(command, device: deviceSample(), uptime: uptime)
    }

    public func stopSSH() async {
        guard let current = ssh else { return }
        sshID = UUID()
        ssh = nil
        sftpMode = "Off"
        sshPort = nil
        hostFingerprint = ""
        sshExpiry?.cancel()
        await current.stop()
        record("SSH access revoked")
    }

    private var loadedAt = 0
    private var languageModel: GGUF?
    private var languageLoad: Task<GGUF, Error>?
    private var decoding: Task<GGUF.Result, Error>?
    @Published public private(set) var generationMetrics = ""
    @Published public private(set) var generating = false
    public static var ggufAvailable: Bool {
        #if canImport(llama)
        true
        #else
        false
        #endif
    }

    public func loadGGUF(url: URL, sha256: String, context: Int, cpuOnly: Bool) async {
        #if canImport(llama)
        guard active?.secure == true, !modelLoading, inference == nil, prediction == nil, languageModel == nil,
              decoding == nil, Self.canInfer() else { return }
        modelLoading = true
        let ticket = generation
        let start = ProcessInfo.processInfo.systemUptime
        let task = Task.detached { try GGUF(url: url, digest: sha256, cpu: cpuOnly, context: context) }
        languageLoad = task
        defer { modelLoading = false; languageLoad = nil }
        do {
            let engine = try await task.value
            guard !task.isCancelled, generation == ticket, active?.secure == true else { return }
            loadedAt = Int(Date().timeIntervalSince1970)
            languageModel = engine
            modelSummary = engine.summary + " · " + sha256
            generationMetrics = String(format: "Load %.2f s", ProcessInfo.processInfo.systemUptime - start)
            grant(.generate)
        } catch { record("GGUF load failed. Check hash, format, space and context.") }
        #endif
    }

    public func cancelGeneration() { decoding?.cancel() }

    private func complete(_ input: CompletionInput, code: String) async -> HTTPResponse {
        let headers: HTTPHeaders = [.contentType: "application/json", .cacheControl: "no-store"]
        func failure(_ status: HTTPStatusCode) -> HTTPResponse {
            HTTPResponse(statusCode: status, headers: headers,
                         body: Data(#"{"error":{"message":"Local generation unavailable","type":"server_error"}}"#.utf8))
        }
        #if canImport(llama)
        guard Self.canInfer() else { return failure(.serviceUnavailable) }
        guard let engine = languageModel, decoding == nil else { return failure(.conflict) }
        let envelope = CompletionEnvelope()
        let streaming = input.stream == true
        let pair = AsyncStream<Data>.makeStream(bufferingPolicy: .bufferingOldest(260))
        generating = true
        let task = Task { [weak self] in
            defer {
                pair.continuation.finish()
                self?.decoding = nil
                self?.generating = false
            }
            do {
                let result = try await engine.generate(input) { delta in
                    try Task.checkCancellation()
                    if streaming { pair.continuation.yield(try envelope.event(delta)) }
                }
                guard self?.codes[.generate] == code, !Task.isCancelled else { throw CancellationError() }
                self?.inferences += 1
                let rate = Double(result.generated) / max(0.001, result.duration)
                self?.generationMetrics = String(format: "%d tokens · %.1f tokens/s", result.generated, rate)
                    + (result.firstMs.map { String(format: " · first %.0f ms", $0) } ?? "")
                if streaming {
                    pair.continuation.yield(try envelope.event("", final: result))
                    pair.continuation.yield(Data("data: [DONE]\n\n".utf8))
                }
                return result
            } catch {
                if streaming {
                    pair.continuation.yield(Data("data: {\"error\":{\"message\":\"Generation interrupted\"}}\n\n".utf8))
                }
                throw error
            }
        }
        decoding = task
        if streaming {
            pair.continuation.onTermination = { reason in if case .cancelled = reason { task.cancel() } }
            return HTTPResponse(statusCode: .ok, headers: [.contentType: "text/event-stream", .cacheControl: "no-store"] as HTTPHeaders,
                                body: HTTPBodySequence(from: CompletionStream(source: pair.stream)))
        }
        do {
            let result = try await withTaskCancellationHandler(operation: { try await task.value }, onCancel: { task.cancel() })
            guard codes[.generate] == code else { return failure(.locked) }
            return HTTPResponse(statusCode: .ok, headers: headers, body: try envelope.json(text: result.text, result: result))
        } catch { return failure(.badRequest) }
        #else
        return failure(.serviceUnavailable)
        #endif
    }

    private var inference: Inference?
    private var loading: Task<Inference, Error>?
    private var prediction: Task<Data, Error>?
    @Published public private(set) var modelLoading = false
    @Published public private(set) var modelSummary = ""

    public func loadDenseDemo(cpuOnly: Bool) async {
        guard Self.mlxAvailable, let url = Bundle.module.url(forResource: "Linear", withExtension: "hpmlx", subdirectory: "Models") else { return }
        await loadModel(url: url, cpuOnly: cpuOnly)
    }

    static func canInfer(headroom: Int? = ProcessReading.read().headroom) -> Bool {
        (headroom ?? Int.max) >= 128 * 1048576 &&
            ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue
    }

    public func loadModel(url: URL? = nil, cpuOnly: Bool) async {
        guard active?.secure == true, !modelLoading, inference == nil, prediction == nil, languageModel == nil, decoding == nil else { return }
        guard Self.canInfer() else {
            record("Model load deferred due to heat or memory")
            return
        }
        modelLoading = true
        let ticket = generation
        let task = Task.detached(priority: .userInitiated) { try Inference.load(url: url, cpuOnly: cpuOnly) }
        loading = task
        defer { modelLoading = false; loading = nil }
        do {
            let engine = try await task.value
            guard !task.isCancelled, generation == ticket, active?.secure == true else { return }
            inference = engine
            modelSummary = engine.info.name + " · " + engine.info.compute + " · SHA-256 " + engine.info.sha256
            grant(.predict)
        } catch { record("Model failed to load. Check format, size and scalar inputs.") }
    }

    public private(set) var cameraSettings = ""
    private var frame: CameraFrame?
    @Published public private(set) var cameraStarting = false
    #if os(iOS)
    private var capture: CameraCapture?
    private var cameraID = UUID()

    public func enableCamera(front: Bool, hd: Bool, fps: Int, faces: Bool, orientation: AVCaptureVideoOrientation) async {
        guard active?.secure == true, [1, 3, 5].contains(fps), capture == nil, !cameraStarting else { return }
        cameraStarting = true
        let id = cameraID
        let authorized = await AVCaptureDevice.requestAccess(for: .video)
        guard id == cameraID else { return }
        guard authorized, active?.secure == true else {
            cameraStarting = false
            record("Camera permission unavailable")
            return
        }
        let camera = CameraCapture { [weak self] image in
            guard let self, self.cameraID == id else { return }
            guard let image else {
                self.record("Camera unavailable or interrupted")
                self.disable(.camera)
                return
            }
            self.frame = image
            if self.cameraStarting {
                self.cameraStarting = false
                self.grant(.camera)
            }
        }
        cameraSettings = (front ? "Front" : "Rear") + (hd ? " · 720p" : " · VGA") + " · up to \(fps) JPEG fps" + (faces ? " · Vision on" : "")
        capture = camera
        camera.start(front: front, hd: hd, fps: fps, faces: faces, orientation: orientation)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            if self?.cameraID == id, self?.cameraStarting == true {
                self?.record("Camera startup timed out")
                self?.disable(.camera)
            }
        }
    }
    #endif

    private let databases: Database
    private var databaseGrant: (name: String, readOnly: Bool, key: SymmetricKey)?
    @Published public private(set) var codes = [Feature: String]()
    private var expirations = [Feature: Task<Void, Never>]()
    private var busyFeatures = Set<Feature>()

    public func enableDatabase(name: String, readOnly: Bool, key: Data) throws {
        guard active?.secure == true, Database.valid(name), key.count == 32 else { throw Database.Failure.invalid }
        disable(.database)
        databaseGrant = (name, readOnly, SymmetricKey(data: key))
        grant(.database)
    }

    private func grant(_ feature: Feature) {
        codes[feature] = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0.prefix(12)).base64EncodedString() }
        record(feature.label + " enabled for 30 minutes")
        expirations[feature]?.cancel()
        expirations[feature] = Task { [weak self, grantLifetime] in
            do { try await Task.sleep(for: grantLifetime) } catch { return }
            self?.disable(feature)
        }
    }

    public func disable(_ feature: Feature) {
        expirations.removeValue(forKey: feature)?.cancel()
        if feature == .generate {
            languageLoad?.cancel()
            decoding?.cancel()
            languageModel = nil
            generationMetrics = ""
            if inference == nil { modelSummary = "" }
        }
        if feature == .node {
            remoteJob?.cancel()
            nodes.removeAll()
            cursor = 0
            poolRevision = UUID()
            poolDigest = nil
            lastWorker = ""
        }
        if feature == .predict {
            disable(.worker)
            loading?.cancel()
            prediction?.cancel()
            inference = nil
            if languageModel == nil { modelSummary = "" }
        }
        if feature == .camera {
            #if os(iOS)
            cameraSettings = ""
            cameraID = UUID()
            capture?.stop()
            capture = nil
            #endif
            frame = nil
            cameraStarting = false
        }
        if feature == .database { databaseGrant = nil }
        if codes.removeValue(forKey: feature) != nil { record(feature.label + " disabled") }
    }

    private func advanced(_ request: HTTPRequest, ticket: Int) async -> HTTPResponse {
        func reject(_ status: HTTPStatusCode) -> HTTPResponse {
            HTTPResponse(statusCode: status, headers: [.connection: "close", .cacheControl: "no-store"] as HTTPHeaders)
        }
        let models = request.path == "/v1/models"
        let completion = request.path == "/v1/completions"
        let operation = models || completion ? Substring("generate") : request.path.dropFirst("/api/v1/".count)
        let stopping = operation.hasSuffix("/stop")
        let name = stopping ? operation.dropLast(5) : operation
        guard ticket == generation, let active, active.secure,
              let feature = Feature(rawValue: String(name)),
              let code = codes[feature] else { return reject(.locked) }
        guard (models ? request.method == .GET : request.method == .POST),
              (models ? request.headers[HTTPHeader("Origin")] ?? active.url : request.headers[HTTPHeader("Origin")]) == active.url,
              let authorization = request.headers[.authorization] else { return reject(.forbidden) }
        if feature == .worker {
            guard !stopping, authenticateWorker(authorization, ticket: ticket) else { return reject(.forbidden) }
        } else {
            guard let supplied = request.headers[HTTPHeader("X-HomePad-Code")], supplied.utf8.count == 16,
                  SHA256.hash(data: Data(supplied.utf8)) == SHA256.hash(data: Data(code.utf8)) else { return reject(.forbidden) }
        }
        if models {
            guard request.query.isEmpty, request.headers[.transferEncoding] == nil,
                  (request.headers[.contentLength] ?? "0") == "0" else { return reject(.badRequest) }
            let list = #"{"object":"list","data":[{"id":"local-gguf","object":"model","created":\#(loadedAt),"owned_by":"local"}]}"#
            return HTTPResponse(statusCode: .ok, headers: [.contentType: "application/json", .cacheControl: "no-store"] as HTTPHeaders,
                                body: Data(list.utf8))
        }
        guard request.query.isEmpty, request.headers[.transferEncoding] == nil,
              let length = Int(request.headers[.contentLength] ?? ""), (1...(feature == .database ? 720000 : 16384)).contains(length) else { return reject(.badRequest) }
        if stopping {
            guard length == 2, let payload = try? await request.bodyData, payload == Data("{}".utf8),
                  ticket == generation, codes[feature] == code else { return reject(.badRequest) }
            disable(feature)
            return HTTPResponse(statusCode: .ok, headers: [.contentType: "application/json", .cacheControl: "no-store"] as HTTPHeaders, body: payload)
        }
        guard feature == .generate || busyFeatures.insert(feature).inserted else { return reject(.conflict) }
        defer { if feature != .generate { busyFeatures.remove(feature) } }
        guard let body = try? await request.bodyData, body.count == length,
              codes[feature] == code, ticket == generation else { return reject(.locked) }
        do {
            let data: Data
            switch feature {
            case .generate:
                if !completion && body == Data("{}".utf8) {
                    cancelGeneration()
                    return HTTPResponse(statusCode: .ok, headers: [.contentType: "application/json"] as HTTPHeaders, body: body)
                }
                guard completion, let input = try? CompletionInput.parse(body) else {
                    return HTTPResponse(statusCode: .badRequest, headers: [.contentType: "application/json"] as HTTPHeaders,
                                        body: Data(#"{"error":{"type":"invalid_request_error","message":"Check model, prompt and limits"}}"#.utf8))
                }
                return await complete(input, code: code)
            case .node:
                guard !nodes.isEmpty else { return reject(.locked) }
                let node = nodes[cursor]
                cursor = (cursor + 1) % nodes.count
                let task = Task { try await node.send(body) }
                remoteJob = task
                defer { remoteJob = nil }
                do { data = try await withTaskCancellationHandler(operation: { try await task.value }, onCancel: { task.cancel() }) }
                catch {
                    if codes[feature] == code { lastWorker = node.endpoint.url + " · failed" }
                    return reject(.badGateway)
                }
                if codes[feature] == code { lastWorker = node.endpoint.url + " · succeeded" }
            case .worker, .predict:
                guard prediction == nil else { return reject(.conflict) }
                guard let inference, Self.canInfer()
                    else { return reject(.serviceUnavailable) }
                let task = Task { try await inference.run(body) }
                prediction = task
                defer { prediction = nil }
                let result = try await withTaskCancellationHandler(operation: { try await task.value }, onCancel: { task.cancel() })
                if generation == ticket { inferences += 1 }
                if feature == .worker, let deviceSample {
                    let device = try JSONSerialization.jsonObject(with: JSONEncoder().encode(deviceSample()))
                    let reply = try JSONSerialization.jsonObject(with: result)
                    data = try JSONSerialization.data(withJSONObject: ["device": device, "result": reply])
                } else { data = result }
            case .camera:
                guard let frame, ProcessInfo.processInfo.systemUptime - frame.captured < 3 else { return reject(.serviceUnavailable) }
                data = try JSONEncoder().encode(frame)
            case .database:
                guard let grant = databaseGrant else { return reject(.locked) }
                data = try await databases.execute(body, name: grant.name, readOnly: grant.readOnly, secret: grant.key)
            }
            guard codes[feature] == code, ticket == generation else { return reject(.locked) }
            return HTTPResponse(statusCode: .ok, headers: [.contentType: "application/json", .cacheControl: "no-store",
                HTTPHeader("X-Content-Type-Options"): "nosniff"] as HTTPHeaders, body: data)
        } catch Database.Failure.denied { return reject(.forbidden) }
        catch Database.Failure.full { return reject(.payloadTooLarge) }
        catch { return reject(.badRequest) }
    }

    private let sites: Websites
    public convenience init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.init(siteDirectory: base.appendingPathComponent("HomePad Websites", isDirectory: true))
    }

    init(siteDirectory: URL, grantLifetime: Duration = .seconds(1800)) {
        self.grantLifetime = grantLifetime
        databases = Database(siteDirectory.deletingLastPathComponent().appendingPathComponent("HomePad Databases"))
        sites = Websites(base: siteDirectory)
        scripts.accessChanged = { [weak self] enabled in
            self?.record(enabled ? "Script access enabled" : "Script access disabled")
        }
        sites.onRunningChange = { [weak self] count in
            guard let self, count != self.runningSites else { return }
            self.runningSites = count
            self.record("Websites running · " + String(count))
        }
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
        certificateHash = ""
        loginDigest = nil
        sites.identity = nil
        generation += 1
        gateway?.stop()
        gateway = nil
        for feature in Feature.allCases { disable(feature) }
        scripts.disable()
        deviceSample = nil
        desired = nil
        active = nil
        let previous = worker
        let listener = server
        server = nil
        worker = nil
        previous?.cancel()
        await stopSSH()
        await stopWebsites()
        await disableFiles()
        await listener?.stop()
        await previous?.value
        if listener != nil { record("Listener stopped") }
    }

    public func start(_ spec: Listener, password: String, identity: SecIdentity? = nil, device: @escaping @MainActor () -> Device) async throws {
        guard (20...128).contains(password.utf8.count), Set(password.utf8).count >= 8 else { throw CocoaError(.fileReadNoPermission) }
        let credential = "Basic " + Data("\(Self.username):\(password)".utf8).base64EncodedString()
        let digest = SHA256.hash(data: Data(credential.utf8))
        if spec.secure {
            guard let identity else { throw URLError(.clientCertificateRequired) }
            try Worker.validate(identity, for: spec.ip)
        }
        let pin = try identity.map(Worker.fingerprint) ?? ""
        if desired == spec, server != nil, loginDigest == digest, certificateHash == pin { return }
        let ticket = generation + 1
        await stop()
        guard ticket == generation else { throw CancellationError() }
        func makeServer(_ address: some SocketAddress) -> HTTPServer {
            HTTPServer(config: .init(address: address, timeout: 1800, sharedRequestBufferSize: 65536, sharedRequestReplaySize: 0, logger: .disabled))
        }
        let http: HTTPServer
        if spec.secure {
            guard let identity else { throw URLError(.clientCertificateRequired) }
            sites.identity = identity
            certificateHash = pin
            let relay = try SecureGateway(spec: spec, identity: identity)
            gateway = relay
            http = makeServer(sockaddr_un.unix(path: relay.path))
        } else {
            http = makeServer(try sockaddr_in.inet(ip4: spec.ip, port: spec.port))
        }
        guard let resource = Bundle.module.url(forResource: "dashboard", withExtension: "html") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let html = try Data(contentsOf: resource)
        requests = 0
        inferences = 0
        loginDigest = digest
        desired = spec
        server = http
        await http.appendRoute("*") { [weak self] request in
            var request = request
            if spec.secure, let peer = spec.allowedClient {
                // The Unix listener has exactly one authorized upstream peer.
                request.remoteAddress = .ip4(peer, port: 0)
            }
            // Trust the socket peer only. Forwarding headers are client-controlled.
            guard spec.accepts(request),
                  case let .ip4(peer, _) = request.remoteAddress,
                  spec.allowedClient == nil || spec.allowedClient == peer else { return HTTPResponse(statusCode: .forbidden) }
            await self?.countRequest(ticket)
            let header = request.headers[.authorization] ?? ""
            let valid: Bool
            if request.path == "/api/v1/worker" {
                valid = await self?.authenticateWorker(header, ticket: ticket) == true
            } else {
                valid = header.utf8.count < 256 && SHA256.hash(data: Data(header.utf8)) == digest
            }
            if await self?.permit(peer, valid: valid || header.isEmpty) != true {
                return HTTPResponse(statusCode: .tooManyRequests)
            }
            guard valid else {
                return HTTPResponse(statusCode: .unauthorized, headers: [HTTPHeader("WWW-Authenticate"): "Basic realm=\"HomePad\""] as HTTPHeaders)
            }
            if request.path.hasPrefix("/api/v1/") || ["/v1/completions", "/v1/models"].contains(request.path) {
                return await self?.advanced(request, ticket: ticket) ?? HTTPResponse(statusCode: .serviceUnavailable)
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
                gateway?.stop()
                gateway = nil
                for feature in Feature.allCases { disable(feature) }
                scripts.disable()
                deviceSample = nil
                active = nil
                server = nil
                await stopSSH()
                await stopWebsites()
                await disableFiles()
                record("Listener ended. Check Wi-Fi and port.")
            }
        }
        do {
            try await http.waitUntilListening(timeout: 3)
            guard generation == ticket, server != nil else { throw CancellationError() }
            if let gateway {
                try await gateway.start { [weak self] in
                    Task { @MainActor in
                        guard let self, self.generation == ticket else { return }
                        self.record("TLS listener failed")
                        await self.stop()
                    }
                }
                guard generation == ticket, server != nil else { throw CancellationError() }
            }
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
            HTTPHeader("Content-Security-Policy"): "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; media-src 'self'; img-src data:; frame-ancestors 'none'; base-uri 'none'",
            HTTPHeader("X-Content-Type-Options"): "nosniff", HTTPHeader("Cross-Origin-Resource-Policy"): "same-origin"]
        if path == "/" {
            record("Dashboard opened")
            headers[.contentType] = "text/html; charset=utf-8"
            return HTTPResponse(statusCode: .ok, headers: headers, body: html)
        }
        var services = [["name": name, "state": "running", "id": id, "endpoint": active.url,
                         "backend": "FlyingFox", "security": active.secure ? "TLS · exact peer" : "Development HTTP"]] + sites.services()
        if !guestState.isEmpty && active.secure {
            services.append(["id": "linux", "name": "Linux diagnostic", "state": guestState,
                             "backend": "LinuxRunner interpreter", "security": "Fixed guest · local start only"])
        }
        if let sshPort {
            services.append(["id": "ssh", "name": "Restricted SSH", "state": "listening", "backend": "SwiftNIO SSH",
                "endpoint": active.ip + ":" + String(sshPort), "security": "Ed25519"])
        }
        for feature in Feature.allCases where codes[feature] != nil {
            let state = feature == .node ? "selected" : (busyFeatures.contains(feature) || feature == .generate && generating) ? "busy" : "ready"
            services.append(["name": feature.label, "state": state, "id": feature.rawValue,
                "backend": feature == .node ? "remote" : "native", "endpoint": feature == .generate ? "/v1/completions" : "/api/v1/" + feature.rawValue, "security": "HTTPS + local grant"])
        }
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
            var metrics = ["cores": ProcessInfo.processInfo.processorCount,
                           "dashboardRequests": requests, "completedLocalInferences": inferences,
                                 "physicalMemoryMiB": Int(ProcessInfo.processInfo.physicalMemory / 1048576)]
            metrics["httpsReceivedBytes"] = gateway?.received
            metrics["httpsSentBytes"] = gateway?.sent
            metrics["httpsConnections"] = gateway?.count
            status["metrics"] = metrics
            if path == "/api/status" { data = status }
            else {
                let capabilities: [String: Any] = [
                    "secure": active.secure, "guest": active.secure ? guestState : "", "gguf": Self.ggufAvailable, "generate": codes[.generate] != nil, "generationMetrics": generationMetrics, "tunnel": Listener.isSharedAddress(active.ip), "ssh": sshPort ?? 0, "sftp": sftpMode, "node": nodeAddress, "lastWorker": lastWorker, "predict": codes[.predict] != nil, "camera": codes[.camera] != nil, "database": codes[.database] == nil ? "Off" : databaseGrant?.readOnly == true ? "Read only" : "Read and write",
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

extension DashboardService {
    public enum LocalAction {
        case list, export, add(Data), remove
    }

    public func hosted(_ action: LocalAction, path: String, grant: String) async throws -> ([HostedItem], Data?) {
        guard grant == fileCode, let share else { throw FileIssue.unavailable }
        let result: ([HostedItem], Data?)
        switch action {
        case .list: result = (try await share.listing(path), nil)
        case .export: result = ([], try await share.export(path))
        case .add(let data):
            try await share.add(data, path: path)
            result = ([], nil)
        case .remove:
            try await share.remove(path)
            result = ([], nil)
        }
        guard fileCode == grant else { throw FileIssue.unavailable }
        if case .add = action { record("File upload completed") }
        if case .remove = action { record("File deletion completed") }
        return result
    }

    public enum DatabaseAction: String { case create, schema, backup, restore }

    public func manage(_ action: DatabaseAction, grant: String, archive: Data? = nil) async throws -> Data? {
        guard codes[.database] == grant, let databaseGrant else { throw Database.Failure.denied }
        var request = ["action": action.rawValue]
        if action == .restore {
            guard let archive, archive.count <= 524316 else { throw Database.Failure.invalid }
            request["archive"] = archive.base64EncodedString()
        }
        let reply = try await databases.execute(JSONEncoder().encode(request), name: databaseGrant.name,
                                                readOnly: databaseGrant.readOnly, secret: databaseGrant.key)
        guard codes[.database] == grant else { throw Database.Failure.denied }
        record("SQLite " + action.rawValue + " completed")
        if action == .backup {
            struct Backup: Decodable { let archive: Data }
            return try JSONDecoder().decode(Backup.self, from: reply).archive
        }
        return nil
    }
}
