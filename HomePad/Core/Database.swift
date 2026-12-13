import Foundation
import CryptoKit
import SQLite3

/// One small SQLite image per name. The only bytes persisted are authenticated
/// ciphertext. Clients never supply SQL or a raw SQLite image.
actor Database {
    struct Request: Decodable {
        let action: String
        let records: [String: String]?
        let key: String?
        let archive: Data?
    }
    enum Failure: Error { case invalid, denied, full, storage }
    private let directory: URL
    private let limit = 524288
    init(_ directory: URL) { self.directory = directory }

    static func valid(_ name: String) -> Bool {
        (1...32).contains(name.utf8.count) && name.utf8.allSatisfy {
            (97...122).contains($0) || (48...57).contains($0) || $0 == 45
        }
    }

    func execute(_ body: Data, name: String, readOnly: Bool, secret: SymmetricKey) throws -> Data {
        guard Self.valid(name), body.count <= 720000 else { throw Failure.invalid }
        let request = try JSONDecoder().decode(Request.self, from: body)
        let action = request.action
        let write = ["create", "put", "delete", "restore"].contains(action)
        guard !readOnly || !write else { throw Failure.denied }
        let file = directory.appendingPathComponent(name + ".sealed")
        let context = Data(("HomePad.SQLite.1." + name).utf8)
        let exists = FileManager.default.fileExists(atPath: file.path)
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open(":memory:", &db) == SQLITE_OK else { throw Failure.storage }
        func run(_ sql: String) throws {
            guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw Failure.storage }
        }
        try run("PRAGMA temp_store=MEMORY")
        var bytes = 0
        if action == "create" {
            guard !exists else { throw Failure.invalid }
            try run("CREATE TABLE records (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL) WITHOUT ROWID")
        } else {
            let archive: Data
            if action == "restore" {
                guard let data = request.archive else { throw Failure.invalid }
                archive = data
            } else {
                guard exists else { throw Failure.invalid }
                let handle = try FileHandle(forReadingFrom: file)
                defer { try? handle.close() }
                archive = try handle.read(upToCount: limit + 29) ?? Data()
            }
            guard archive.count <= limit + 28 else { throw Failure.full }
            bytes = archive.count
            let plain = try AES.GCM.open(AES.GCM.SealedBox(combined: archive), using: secret, authenticating: context)
            if action == "backup" {
                return try JSONSerialization.data(withJSONObject: ["archive": archive.base64EncodedString()])
            }
            guard let buffer = sqlite3_malloc(Int32(limit)) else { throw Failure.storage }
            let raw = buffer.assumingMemoryBound(to: UInt8.self)
            plain.copyBytes(to: raw, count: plain.count)
            // FREEONCLOSE also releases the buffer on deserialize failure.
            guard sqlite3_deserialize(db, "main", raw, Int64(plain.count), Int64(limit),
                                      UInt32(SQLITE_DESERIALIZE_FREEONCLOSE)) == SQLITE_OK else { throw Failure.storage }
        }
        try run("PRAGMA max_page_count=128")
        func statement(_ sql: String, _ values: [String]) throws -> OpaquePointer {
            var ptr: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &ptr, nil) == SQLITE_OK, let ptr else { throw Failure.storage }
            for (i, value) in values.enumerated() {
                guard !value.utf8.contains(0), value.utf8.count <= (i == 0 ? 128 : 4096),
                      i != 0 || !value.isEmpty,
                      sqlite3_bind_text(ptr, Int32(i+1), value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) == SQLITE_OK
                else { sqlite3_finalize(ptr); throw Failure.invalid }
            }
            return ptr
        }
        var rows = [[String]]()
        switch action {
        case "put", "delete":
            let deleting = action == "delete"
            let changes = deleting ? [request.key ?? "": ""] : request.records ?? [:]
            guard (1...64).contains(changes.count) else { throw Failure.invalid }
            try run("BEGIN")
            for (key, value) in changes {
                let ptr = try deleting ? statement("DELETE FROM records WHERE key=?", [key])
                    : statement("INSERT OR REPLACE INTO records VALUES(?,?)", [key, value])
                defer { sqlite3_finalize(ptr) }
                guard sqlite3_step(ptr) == SQLITE_DONE else { throw Failure.full }
            }
            try run("COMMIT")
        case "list", "get", "schema":
            let ptr: OpaquePointer
            if action == "schema" { ptr = try statement("SELECT name,sql FROM sqlite_schema WHERE type='table'", []) }
            else if action == "get" { ptr = try statement("SELECT key,value FROM records WHERE key=?", [request.key ?? ""]) }
            else if let after = request.key {
                ptr = try statement("SELECT key,value FROM records WHERE key>? ORDER BY key LIMIT 50", [after])
            } else { ptr = try statement("SELECT key,value FROM records ORDER BY key LIMIT 50", []) }
            defer { sqlite3_finalize(ptr) }
            var result = sqlite3_step(ptr)
            while result == SQLITE_ROW {
                rows.append([String(cString: sqlite3_column_text(ptr, 0)), String(cString: sqlite3_column_text(ptr, 1))])
                result = sqlite3_step(ptr)
            }
            guard result == SQLITE_DONE else { throw Failure.storage }
        case "create", "restore": break
        default: throw Failure.invalid
        }
        if write {
            var size: Int64 = 0
            guard let raw = sqlite3_serialize(db, "main", &size, 0) else { throw Failure.storage }
            defer { sqlite3_free(raw) }
            guard size > 0, size <= limit else { throw Failure.full }
            let sealed = try AES.GCM.seal(Data(bytes: raw, count: Int(size)), using: secret, authenticating: context)
            guard let data = sealed.combined else { throw Failure.storage }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if !exists, try FileManager.default.contentsOfDirectory(atPath: directory.path).count >= 16 { throw Failure.full }
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            bytes = data.count
        }
        return try JSONSerialization.data(withJSONObject: ["name": name, "bytes": bytes, "rows": rows] as [String: Any])
    }
}
