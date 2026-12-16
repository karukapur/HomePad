import Foundation
import Darwin
import FlyingSocks

enum FileIssue: Error {
    case invalid, missing, conflict, capacity, oversized, unavailable
}

/// Hold the authorized directory open. Resolve one component at a time so a
/// symlink in an intermediate directory cannot redirect a request.
final class FileStore {
    struct Entry: Encodable {
        let name: String
        let dir: Bool
        let size: Int64
        let modified: Int
    }

    let root: FileHandle
    let scope: URL?
    static let maxItems = 5000
    static let reserve = 256 * 1024 * 1024
    static let maxUpload = 4 * 1024 * 1024 * 1024

    init(directory: URL, scoped: Bool = false) throws {
        if scoped && !directory.startAccessingSecurityScopedResource() { throw FileIssue.unavailable }
        let fd = open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard fd >= 0 else {
            if scoped { directory.stopAccessingSecurityScopedResource() }
            throw FileIssue.unavailable
        }
        root = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        scope = scoped ? directory : nil
    }

    deinit { scope?.stopAccessingSecurityScopedResource() }

    static func local() throws -> FileStore {
        let manager = FileManager.default
        let base = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                   appropriateFor: nil, create: true)
        let directory = base.appendingPathComponent("HomePad Files", isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = try FileStore(directory: directory)
        // Only the app-private root receives staging files. A killed process
        // cannot execute the normal upload defer block.
        for name in try manager.contentsOfDirectory(atPath: directory.path) where name.hasPrefix(".homepad-") {
            if UUID(uuidString: String(name.dropFirst(9))) != nil {
                _ = unlinkat(store.root.fileDescriptor, name, 0)
            }
        }
        return store
    }

    static func valid(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.first != 46 && name.utf8.count <= 240 &&
        !name.utf8.contains(47) && !name.utf8.contains(92) && !name.utf8.contains(58) &&
        name.rangeOfCharacter(from: .controlCharacters) == nil
    }

    func folder(_ path: String) throws -> FileHandle {
        if path.isEmpty { return root }
        let parts = path.components(separatedBy: "/")
        guard parts.count <= 32, path.utf8.count <= 2048, parts.allSatisfy(Self.valid) else {
            throw FileIssue.invalid
        }
        var current = root
        for part in parts {
            let fd = openat(current.fileDescriptor, part, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
            guard fd >= 0 else { throw FileIssue.missing }
            current = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        }
        return current
    }

    func parent(_ path: String) throws -> (FileHandle, String) {
        var parts = path.components(separatedBy: "/")
        guard let name = parts.popLast(), Self.valid(name), parts.count < 32,
              path.utf8.count <= 2048 else { throw FileIssue.invalid }
        return try (folder(parts.joined(separator: "/")), name)
    }

    func free() throws -> Int {
        var info = statfs()
        guard fstatfs(root.fileDescriptor, &info) == 0 else { throw FileIssue.unavailable }
        return Int(info.f_bavail) * Int(info.f_bsize)
    }

    func list(_ path: String) throws -> [Entry] {
        let dir = try folder(path)
        let fd = openat(dir.fileDescriptor, ".", O_RDONLY | O_DIRECTORY)
        guard fd >= 0 else { throw FileIssue.missing }
        guard let stream = fdopendir(fd) else { close(fd); throw FileIssue.unavailable }
        defer { closedir(stream) }
        var entries = [Entry]()
        while let item = readdir(stream) {
            let name = withUnsafeBytes(of: item.pointee.d_name) {
                String(validatingCString: $0.baseAddress!.assumingMemoryBound(to: CChar.self))
            }
            guard let name, Self.valid(name) else { continue }
            var info = stat()
            guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { continue }
            let kind = info.st_mode & S_IFMT
            guard kind == S_IFDIR || (kind == S_IFREG && info.st_nlink == 1) else { continue }
            guard entries.count < Self.maxItems else { throw FileIssue.oversized }
            entries.append(Entry(name: name, dir: kind == S_IFDIR, size: info.st_size,
                                 modified: info.st_mtimespec.tv_sec * 1000))
        }
        return entries
    }

    func read(_ path: String) throws -> (FileHandle, Int, String) {
        let (dir, name) = try parent(path)
        let fd = openat(dir.fileDescriptor, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { throw FileIssue.missing }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1 else {
            throw FileIssue.invalid
        }
        return (handle, Int(info.st_size), name)
    }

    func checkRoom(for path: String) throws {
        let directory = path.components(separatedBy: "/").dropLast().joined(separator: "/")
        guard try list(directory).count < Self.maxItems else { throw FileIssue.oversized }
    }

    func change(_ action: String, path: String, newName: String?) throws {
        let (dir, name) = try parent(path)
        let fd = dir.fileDescriptor
        defer { withExtendedLifetime(dir) {} }
        switch action {
        case "mkdir":
            try checkRoom(for: path)
            guard mkdirat(fd, name, 0o700) == 0 else { throw FileIssue.conflict }
        case "rename":
            guard let newName, Self.valid(newName), path.utf8.count - name.utf8.count + newName.utf8.count <= 2048 else { throw FileIssue.invalid }
            guard renameatx_np(fd, name, fd, newName, UInt32(RENAME_EXCL)) == 0 else { throw FileIssue.conflict }
        case "delete":
            var info = stat()
            guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { throw FileIssue.missing }
            let flags = info.st_mode & S_IFMT == S_IFDIR ? AT_REMOVEDIR : 0
            guard unlinkat(fd, name, flags) == 0 else { throw FileIssue.conflict }
        default: throw FileIssue.invalid
        }
    }
}

/// FlyingFox's URL initializer reopens by pathname. Stream the validated
/// descriptor instead, including when a concurrent rename changes the path.
struct OpenFileBytes: AsyncBufferedSequence, AsyncBufferedIteratorProtocol {
    typealias Element = UInt8
    let handle: FileHandle
    let share: FileShare
    var remaining: Int
    var offset = 0
    var playbackTicket: String? = nil
    func makeAsyncIterator() -> Self { self }
    mutating func next() async throws -> UInt8? { try await nextBuffer(suggested: 1)?.first }
    mutating func nextBuffer(suggested count: Int) async throws -> Data? {
        if remaining == 0 { return nil }
        try Task.checkCancellation()
        guard await share.permitsStream(playbackTicket) else { throw FileIssue.unavailable }
        let length = Swift.min(count, remaining, 65536)
        var data = Data(count: length)
        let bytes = data.withUnsafeMutableBytes { buffer in
            pread(handle.fileDescriptor, buffer.baseAddress, length, off_t(offset))
        }
        guard bytes > 0 else { throw FileIssue.unavailable }
        data.count = bytes
        offset += bytes
        remaining -= bytes
        return data
    }
}
