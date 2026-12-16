import Foundation
import CryptoKit
import FlyingFox

actor FileShare {
    private let store: FileStore
    private let readOnly: Bool
    private let key: SHA256.Digest
    private var enabled = true
    private var uploading = false
    private var players = [String: Playback]()
    private var tickets = [String: (path: String, until: Date)]()
    private let expires = Date().addingTimeInterval(1800)
    var available: Bool { enabled && Date() < expires }

    init(store: FileStore, readOnly: Bool, code: String) {
        self.store = store
        self.readOnly = readOnly
        key = SHA256.hash(data: Data(code.utf8))
    }

    func permitsStream(_ ticket: String?) -> Bool {
        guard available else { return false }
        guard let ticket else { return true } // Ordinary authenticated download.
        return players[ticket] != nil
    }

    func revoke() { enabled = false; tickets.removeAll(); players.removeAll() }

    func handle(_ request: HTTPRequest, origin: String) async -> HTTPResponse {
        var headers: HTTPHeaders = [.cacheControl: "no-store", .contentType: "application/json",
            HTTPHeader("X-Content-Type-Options"): "nosniff", HTTPHeader("Content-Security-Policy"): "sandbox; default-src 'none'",
            HTTPHeader("Cross-Origin-Resource-Policy"): "same-origin", HTTPHeader("Referrer-Policy"): "no-referrer"]
        func failure(_ status: HTTPStatusCode) -> HTTPResponse {
            headers[.connection] = "close"
            return HTTPResponse(statusCode: status, headers: headers)
        }
        guard available else { return failure(.locked) }
        let action = String(request.path.dropFirst("/api/files/".count))
        let path = request.query["path"] ?? ""
        guard request.headers[.transferEncoding] == nil,
              let length = Int(request.headers[.contentLength] ?? "0"), length >= 0,
              length == 0 || action == "upload",
              request.query.count <= 2 else { return failure(.badRequest) }
        do {
            if action == "stream", request.method == .GET {
                guard case let .ip4(peer, _) = request.remoteAddress,
                      let id = request.query["ticket"], let player = players[id], player.peer == peer
                else { return failure(.forbidden) }
                return player.response(request, headers: headers, share: self, ticket: id)
            }
            if action == "download", request.method == .GET {
                guard let token = request.query["ticket"], let grant = tickets.removeValue(forKey: token),
                      grant.until > Date() else { return failure(.forbidden) }
                let (handle, size, name) = try store.read(grant.path)
                let safe = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "download"
                headers[.contentType] = "application/octet-stream"
                headers[HTTPHeader("Content-Disposition")] = "attachment; filename*=UTF-8''\(safe)"
                let bytes = OpenFileBytes(handle: handle, share: self, remaining: size)
                return HTTPResponse(statusCode: .ok, headers: headers,
                                    body: HTTPBodySequence(from: bytes, count: size, suggestedBufferSize: 65536))
            }
            guard let code = request.headers[HTTPHeader("X-HomePad-Key")], code.utf8.count <= 64,
                  SHA256.hash(data: Data(code.utf8)) == key else { return failure(.forbidden) }
            if action == "list", request.method == .GET {
                struct Listing: Encodable {
                    let entries: [FileStore.Entry]
                    let free: Int
                    let readOnly: Bool
                }
                let listing = try Listing(entries: store.list(path), free: store.free(), readOnly: readOnly)
                return try HTTPResponse(statusCode: .ok, headers: headers, body: JSONEncoder().encode(listing))
            }
            guard request.headers[HTTPHeader("Origin")] == origin else { return failure(.forbidden) }
            if action == "play", request.method == .POST {
                guard case let .ip4(peer, _) = request.remoteAddress else { return failure(.forbidden) }
                let player = try Playback(store: store, path: path, peer: peer)
                players = players.filter { $0.value.peer != peer }
                guard players.count < 8 else { return failure(.tooManyRequests) }
                let token = UUID().uuidString
                players[token] = player
                return try HTTPResponse(statusCode: .ok, headers: headers,
                                        body: JSONEncoder().encode(["ticket": token, "type": player.type]))
            }
            if action == "unplay", request.method == .POST {
                guard let id = request.query["ticket"], let player = players[id],
                      case let .ip4(peer, _) = request.remoteAddress, player.peer == peer else { return failure(.notFound) }
                players.removeValue(forKey: id)
                return HTTPResponse(statusCode: .noContent, headers: headers)
            }
            if action == "ticket", request.method == .POST {
                tickets = tickets.filter { $0.value.until > Date() }
                guard tickets.count < 16 else { return failure(.tooManyRequests) }
                _ = try store.read(path)
                let token = UUID().uuidString
                tickets[token] = (path, Date().addingTimeInterval(30))
                return try HTTPResponse(statusCode: .ok, headers: headers, body: JSONEncoder().encode(["ticket": token]))
            }
            guard !readOnly else { return failure(.forbidden) }
            guard !uploading else { return failure(.conflict) }
            if action == "upload", request.method == .PUT {
                guard request.headers[.contentLength] != nil else { return failure(.lengthRequired) }
                uploading = true
                defer { uploading = false }
                try await upload(path, length: length, body: request.bodySequence)
            } else {
                guard request.method == .POST, action != "upload" else { return failure(.methodNotAllowed) }
                if action == "delete", request.headers[HTTPHeader("X-HomePad-Confirm")] != "delete" {
                    return failure(.forbidden)
                }
                try store.change(action, path: path, newName: request.query["name"])
            }
            return HTTPResponse(statusCode: .noContent, headers: headers)
        } catch FileIssue.invalid { return failure(.badRequest) }
        catch FileIssue.missing { return failure(.notFound) }
        catch FileIssue.conflict { return failure(.conflict) }
        catch FileIssue.oversized { return failure(.payloadTooLarge) }
        catch FileIssue.capacity { return failure(HTTPStatusCode(507, phrase: "Insufficient Storage")) }
        catch { return failure(.internalServerError) }
    }

    private func upload(_ path: String, length: Int, body: HTTPBodySequence) async throws {
        guard length <= FileStore.maxUpload else { throw FileIssue.oversized }
        guard try store.free() >= length + FileStore.reserve else { throw FileIssue.capacity }
        let (dir, name) = try store.parent(path)
        let fd = dir.fileDescriptor
        var info = stat()
        guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) != 0, errno == ENOENT else { throw FileIssue.conflict }
        try store.checkRoom(for: path)
        let staging = store.root.fileDescriptor
        let temporary = ".homepad-" + UUID().uuidString
        let raw = openat(staging, temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard raw >= 0 else { throw FileIssue.unavailable }
        let file = FileHandle(fileDescriptor: raw, closeOnDealloc: true)
        defer { withExtendedLifetime(dir) { _ = unlinkat(staging, temporary, 0) } }
        var received = 0
        for try await chunk in body {
            try Task.checkCancellation()
            guard available, chunk.count <= length - received else { throw FileIssue.invalid }
            try file.write(contentsOf: chunk)
            received += chunk.count
        }
        try file.close()
        try Task.checkCancellation()
        guard available, received == length else { throw FileIssue.invalid }
        guard renameatx_np(staging, temporary, fd, name, UInt32(RENAME_EXCL)) == 0 else { throw FileIssue.conflict }
    }
}

extension FileShare {
    func permitsDeployment(_ request: HTTPRequest) -> Bool {
        guard available, !readOnly, let code = request.headers[HTTPHeader("X-HomePad-Key")],
              code.utf8.count <= 64 else { return false }
        return SHA256.hash(data: Data(code.utf8)) == key
    }

    // Serialize with NAS writes. Copy only known public asset types, never
    // follow links or expose the original mutable folder to the site listener.
    func snapshot(_ path: String, to destination: URL) throws -> (Int, Int) {
        guard available, !readOnly, !uploading else { throw FileIssue.conflict }
        guard !path.isEmpty else { throw FileIssue.invalid }
        _ = try store.folder(path)
        _ = try store.read(path + "/index.html")
        var pending = [(path, destination)]
        var count = 0
        var visited = 0
        var bytes = 0
        while let (folder, output) = pending.popLast() {
            for entry in try store.list(folder) {
                try Task.checkCancellation()
                visited += 1
                guard visited <= 2000 else { throw FileIssue.oversized }
                let source = folder + "/" + entry.name
                let target = output.appendingPathComponent(entry.name)
                if entry.dir {
                    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
                    pending.append((source, target))
                    continue
                }
                guard Website.types[target.pathExtension.lowercased()] != nil else { continue }
                let (input, size, _) = try store.read(source)
                guard size <= 256 * 1024 * 1024 - bytes else { throw FileIssue.oversized }
                guard try store.free() >= size + FileStore.reserve else { throw FileIssue.capacity }
                guard FileManager.default.createFile(atPath: target.path, contents: nil) else { throw FileIssue.unavailable }
                let writer = try FileHandle(forWritingTo: target)
                var remaining = size
                while remaining > 0 {
                    try Task.checkCancellation()
                    guard let chunk = try input.read(upToCount: min(65536, remaining)), !chunk.isEmpty else {
                        throw FileIssue.unavailable
                    }
                    try writer.write(contentsOf: chunk)
                    remaining -= chunk.count
                }
                try writer.close()
                count += 1
                bytes += size
            }
        }
        return (count, bytes)
    }
}

public struct HostedItem: Identifiable, Sendable {
    public let id: String
    public let folder: Bool
    public let size: Int64
}

extension FileShare {
    func listing(_ path: String) throws -> [HostedItem] {
        guard available else { throw FileIssue.unavailable }
        return try store.list(path).map { HostedItem(id: $0.name, folder: $0.dir, size: $0.size) }
            .sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    func export(_ path: String) throws -> Data {
        guard available else { throw FileIssue.unavailable }
        let (file, size, _) = try store.read(path)
        defer { try? file.close() }
        guard size <= 8 * 1024 * 1024 else { throw FileIssue.oversized }
        let data = try file.read(upToCount: size + 1) ?? Data()
        guard data.count == size else { throw FileIssue.conflict }
        return data
    }

    func add(_ data: Data, path: String) async throws {
        guard available, !readOnly, !uploading, data.count <= 8 * 1024 * 1024 else { throw FileIssue.unavailable }
        uploading = true
        defer { uploading = false }
        try await upload(path, length: data.count, body: HTTPBodySequence(data: data))
    }

    func remove(_ path: String) throws {
        guard available, !readOnly, !uploading else { throw FileIssue.unavailable }
        try store.change("delete", path: path, newName: nil)
    }
}
