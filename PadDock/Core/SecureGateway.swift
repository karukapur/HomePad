import Foundation
import Network
import Security
import CFNetwork

// Bound the bytes FlyingFox can accumulate before dispatch, including on reuse.
// CFNetwork reads the head. Only unambiguous fixed-length requests may pass.
struct RequestBudget {
    let site: Bool
    private var head = Data()
    private var remaining = 0

    init(site: Bool = false) { self.site = site }

    mutating func accepts(_ bytes: Data) -> Bool {
        var cursor = bytes.startIndex
        while cursor < bytes.endIndex {
            if remaining > 0 {
                let n = min(remaining, bytes.endIndex - cursor)
                remaining -= n
                cursor += n
                continue
            }
            let byte = bytes[cursor]
            cursor += 1
            guard head.count < 16384, byte != 0,
                  byte != 10 || head.last == 13, head.last != 13 || byte == 10 else { return false }
            head.append(byte)
            guard byte == 10, head.suffix(4).elementsEqual([13,10,13,10]) else { continue }
            let message = CFHTTPMessageCreateEmpty(nil, true).takeRetainedValue()
            guard head.withUnsafeBytes({ CFHTTPMessageAppendBytes(message, $0.bindMemory(to: UInt8.self).baseAddress!, $0.count) }),
                  CFHTTPMessageIsHeaderComplete(message),
                  let text = String(data: head, encoding: .utf8) else { return false }
            let lines = text.components(separatedBy: "\r\n")
            guard lines.count <= 103 else { return false }
            var length: Int?
            for field in lines.dropFirst().dropLast(2) {
                guard let separator = field.firstIndex(of: ":") else { return false }
                let key = field[..<separator]
                guard !key.isEmpty, key.utf8.allSatisfy({ $0 > 32 && $0 < 127 }) else { return false }
                switch key.lowercased() {
                case "transfer-encoding", "upgrade": return false
                case "content-length":
                    let value = field[field.index(after: separator)...].trimmingCharacters(in: .whitespaces)
                    guard length == nil, let size = Int(value), size >= 0, String(size) == value else { return false }
                    length = size
                default: break
                }
            }
            let upload = lines[0].hasPrefix("PUT /api/files/upload?")
            remaining = length ?? 0
            guard remaining <= (site ? 0 : upload ? FileStore.maxUpload : 720000) else { return false }
            head.removeAll(keepingCapacity: true)
        }
        return true
    }
}

/// Network.framework terminates TLS. Only the approved peer reaches the
/// sandbox-private Unix socket, where FlyingFox handles HTTP as usual.
@MainActor final class SecureGateway {
    private let listener: NWListener
    let path: String
    private(set) var received = 0
    private(set) var sent = 0
    var count: Int { connections.count }
    private var connections = [UUID: (NWConnection, NWConnection)]()
    private var deadlines = [UUID: Task<Void, Never>]()
    private var pending: CheckedContinuation<Void, Error>?
    private var stopped = false
    private let client: IPv4Address
    private let site: Bool
    private var budgets = [UUID: RequestBudget]()
    private var activity = [UUID: TimeInterval]()
    private static var total = 0

    static func admits(local: Int, total: Int, site: Bool) -> Bool {
        local < (site ? 4 : 12) && total < (site ? 12 : 24)
    }

    init(spec: Listener, identity: SecIdentity, site: Bool = false) throws {
        self.site = site
        guard let address = IPv4Address(spec.ip), let allowed = spec.allowedClient,
              let peer = IPv4Address(allowed), let local = sec_identity_create(identity),
              let port = NWEndpoint.Port(rawValue: spec.port) else { throw URLError(.badURL) }
        client = peer
        path = FileManager.default.temporaryDirectory.appendingPathComponent("hp-" + UUID().uuidString.prefix(10)).path
        guard path.utf8.count < 104 else { throw URLError(.badURL) }
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, local)
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv12)
        let parameters = NWParameters(tls: tls)
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(address), port: port)
        listener = try NWListener(using: parameters)
    }

    func start(onFailure: @escaping @MainActor () -> Void) async throws {
        guard !stopped else { throw CancellationError() }
        try await withCheckedThrowingContinuation { continuation in
            pending = continuation
            listener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in
                    guard let self else { connection.cancel(); return }
                    self.accept(connection)
                }
            }
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    guard let self, !self.stopped else { return }
                    switch state {
                    case .ready:
                        self.pending?.resume()
                        self.pending = nil
                    case .failed, .cancelled, .waiting:
                        self.stop()
                        onFailure()
                    default: break
                    }
                }
            }
            listener.start(queue: .main)
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(5))
                if self?.pending != nil { self?.stop() }
            }
        }
    }

    private func accept(_ incoming: NWConnection) {
        guard !stopped, Self.admits(local: connections.count, total: Self.total, site: site), case .hostPort(.ipv4(let ip), _) = incoming.endpoint,
              ip.rawValue == client.rawValue else { incoming.cancel(); return }
        let id = UUID()
        let local = NWConnection(to: .unix(path: path), using: .tcp)
        connections[id] = (incoming, local)
        Self.total += 1
        budgets[id] = RequestBudget(site: site)
        let opened = ProcessInfo.processInfo.systemUptime
        activity[id] = opened
        for connection in [incoming, local] {
            let isLocal = connection === local
            connection.stateUpdateHandler = { [weak self] state in
                switch state {
                // The Unix connection can report failure while its final
                // receive or the corresponding TLS write is still in flight.
                case .failed where isLocal: break
                case .failed, .cancelled, .waiting: Task { @MainActor in self?.close(id) }
                default: break
                }
            }
            connection.start(queue: .main)
        }
        pump(id, incoming, local)
        pump(id, local, incoming)
        deadlines[id] = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                guard let last = self?.activity[id] else { return }
                let now = ProcessInfo.processInfo.systemUptime
                if now - last >= 60 || now - opened >= 1800 { self?.close(id); return }
            }
        }
    }

    private func pump(_ id: UUID, _ source: NWConnection, _ destination: NWConnection) {
        source.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, error in
            Task { @MainActor in
                guard let self, self.connections[id] != nil else { return }

                if error != nil, self.connections[id]?.0 === source { self.close(id); return }
                guard let data, !data.isEmpty else {
                    if done || error != nil { self.finish(id, source: source) }
                    else { self.pump(id, source, destination) }
                    return
                }
                self.activity[id] = ProcessInfo.processInfo.systemUptime
                if self.connections[id]?.0 === source {
                    guard self.budgets[id]?.accepts(data) == true else { self.close(id); return }
                    self.received += data.count
                }
                else { self.sent += data.count }
                let final = done || error != nil
                destination.send(content: data, completion: .contentProcessed { [weak self] error in
                    Task { @MainActor in
                        guard let self, self.connections[id] != nil else { return }
                        if error != nil { self.close(id) }
                        else if final { self.finish(id, source: source) }
                        else { self.pump(id, source, destination) }
                    }
                })
            }
        }
    }

    // A local EOF can follow the headers and body in separate receives.
    // Give TLS a write-close before releasing the connection on peer EOF.
    private func finish(_ id: UUID, source: NWConnection) {
        guard let (client, local) = connections[id], source === local else {
            close(id)
            return
        }
        deadlines[id]?.cancel()
        deadlines[id] = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            self?.close(id)
        }
        client.send(content: nil, contentContext: .finalMessage, isComplete: true,
                    completion: .contentProcessed { [weak self] error in
            if error != nil { Task { @MainActor in self?.close(id) } }
        })
    }

    private func close(_ id: UUID) {
        deadlines.removeValue(forKey: id)?.cancel()
        guard let pair = connections.removeValue(forKey: id) else { return }
        Self.total -= 1
        budgets[id] = nil
        activity[id] = nil
        pair.0.cancel()
        pair.1.cancel()
    }

    func stop() {
        stopped = true
        listener.cancel()
        pending?.resume(throwing: CancellationError())
        pending = nil
        for id in Array(connections.keys) { close(id) }
        try? FileManager.default.removeItem(atPath: path)
    }
}

struct LoginBudget {
    private var failures = [(peer: String, time: TimeInterval)]()
    mutating func check(peer: String, valid: Bool, now: TimeInterval) -> Bool {
        failures.removeAll { now - $0.time >= 60 }
        guard failures.count < 60, failures.lazy.filter({ $0.peer == peer }).count < 10 else { return false }
        if !valid { failures.append((peer, now)) }
        return true
    }
}
