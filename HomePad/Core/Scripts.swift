import Foundation
import Combine
import CryptoKit
import FlyingFox

@MainActor public final class Scripts: ObservableObject {
    struct Job: Codable {
        let language: String
        let source: String
        let minutes: Int
    }
    struct Entry: Codable {
        let time: String
        let language: String
        let state: String
        let output: String
    }
    var accessChanged: ((Bool) -> Void)?
    @Published public private(set) var code: String? {
        didSet { if (oldValue == nil) != (code == nil) { accessChanged?(code != nil) } }
    }
    @Published public private(set) var running = false
    @Published public private(set) var interval = 0
    @Published public private(set) var lastResult = ""
    private var expires = Date.distantPast
    private var expiry: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var interpreter: PythonRun?
    private var scheduled: Job?
    private var history = [Entry]()
    private var sample: (() -> (Device, Int))?

    func enable(lifetime: Double = 1800, sample: @escaping () -> (Device, Int)) {
        guard code == nil else { return }
        self.sample = sample
        code = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0.prefix(9)).base64EncodedString() }
        expires = Date().addingTimeInterval(lifetime)
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(lifetime)) } catch { return }
            self?.disable()
        }
    }

    public func stop() {
        timer?.cancel()
        timer = nil
        scheduled = nil
        interval = 0
        interpreter?.stop()
    }

    public func disable() {
        stop()
        expiry?.cancel()
        code = nil
        sample = nil
        history.removeAll()
        lastResult = ""
    }

    private func record(_ language: String, _ state: String, _ output: String) {
        lastResult = state
        history.insert(Entry(time: Date().ISO8601Format(), language: language, state: state, output: output), at: 0)
        history = Array(history.prefix(10))
    }

    static func utility(_ command: String, device: Device, uptime: Int) -> String? {
        let result: String
        switch command {
        case "date": result = Date().ISO8601Format()
        case "uptime": result = "Dashboard up \(uptime) seconds"
        case "df -h": result = device.storageFreeMb.map { "\($0) MiB available on iPad" } ?? "Storage unavailable"
        case "uname": result = device.model + " " + device.system
        case "help": result = "date, uptime, df -h, uname, echo TEXT"
        default:
            guard command.hasPrefix("echo ") else { return nil }
            result = String(command.dropFirst(5))
        }
        return result
    }

    private func execute(_ job: Job) {
        guard let sample, !running, Date() < expires else { return }
        let (device, uptime) = sample()
        if job.language == "command" {
            let command = job.source.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let result = Self.utility(command, device: device, uptime: uptime) else {
                record(job.language, "Failed", "Unsupported command. Enter help for the list.")
                return
            }
            record(job.language, "Completed", result)
            return
        }
        guard let data = try? JSONEncoder().encode(device),
              var status = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        status["uptime"] = uptime
        guard let snapshot = try? JSONSerialization.data(withJSONObject: status) else { return }
        let run = PythonRun()
        running = true
        interpreter = run
        run.start(job.source, snapshot: String(decoding: snapshot, as: UTF8.self)) { [weak self] state, output in
            self?.running = false
            self?.interpreter = nil
            self?.record(job.language, state, output)
        }
    }

    private func start(_ job: Job) {
        if job.minutes > 0 {
            scheduled = job
            interval = job.minutes
            timer = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(job.minutes * 60)) } catch { return }
                    guard !Task.isCancelled else { return }
                    self?.execute(job)
                }
            }
        }
        execute(job)
    }

    func handle(_ request: HTTPRequest, origin: String) async -> HTTPResponse {
        func reject(_ status: HTTPStatusCode) -> HTTPResponse {
            HTTPResponse(statusCode: status, headers: [.connection: "close", .cacheControl: "no-store"] as HTTPHeaders)
        }
        guard let code, Date() < expires else { return reject(.locked) }
        guard let key = request.headers[HTTPHeader("X-HomePad-Script-Key")], key.utf8.count == 12,
              SHA256.hash(data: Data(key.utf8)) == SHA256.hash(data: Data(code.utf8)) else { return reject(.forbidden) }
        guard request.query.isEmpty, request.headers[.transferEncoding] == nil,
              let length = Int(request.headers[.contentLength] ?? "0"), (0...32768).contains(length) else { return reject(.badRequest) }
        if request.method == .POST {
            guard request.headers[HTTPHeader("Origin")] == origin else { return reject(.forbidden) }
            guard let data = try? await request.bodyData, data.count == length,
                  let job = try? JSONDecoder().decode(Job.self, from: data) else { return reject(.badRequest) }
            guard self.code == code, Date() < expires else { return reject(.locked) }
            if job.language == "stop" { stop() }
            else {
                guard ["python","command"].contains(job.language), [0,1,5,15].contains(job.minutes),
                      !job.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !job.source.utf8.contains(0), job.source.utf8.count <= 8192 else { return reject(.badRequest) }
                guard !running, scheduled == nil else { return reject(.conflict) }
                start(job)
            }
        } else if request.method != .GET || length != 0 { return reject(.badRequest) }
        struct State: Encodable {
            let running: Bool
            let scheduled: Job?
            let history: [Entry]
            let remaining: Int
        }
        let state = State(running: running, scheduled: scheduled, history: history, remaining: Int(expires.timeIntervalSinceNow))
        return HTTPResponse(statusCode: .ok, headers: [.cacheControl: "no-store", .contentType: "application/json",
            HTTPHeader("X-Content-Type-Options"): "nosniff"] as HTTPHeaders, body: (try? JSONEncoder().encode(state)) ?? Data())
    }
}
