import Foundation
import NIOCore
import NIOSSH

/// Adapter between Citadel's decoded operations and PadDock's scoped descriptors.
/// Each SSH session has a separate handle table, used only on the SSH event loop.
final class SFTPStorage: ChannelInboundHandler {
    typealias InboundIn = SFTPMessage
    typealias OutboundOut = SFTPMessage
    private enum Open {
        case directory(ArraySlice<FileStore.Entry>)
        case read(FileHandle, Int)
        case upload(String, Data)
    }
    private let store: FileStore
    private let writable: Bool
    private var initialized = false
    private var handles = [UInt32: Open]()
    private var next: UInt32 = 1
    private var requests = 0
    private var remaining = 32 * 1024 * 1024

    init(store: FileStore, writable: Bool) {
        self.store = store
        self.writable = writable
    }

    private func path(_ value: String) throws -> String {
        if ["/", ".", "/."].contains(value) { return "" }
        var relative = value.hasPrefix("/") ? String(value.dropFirst()) : value
        if relative.hasSuffix("/") { relative.removeLast() }
        _ = try store.parent(relative)
        return relative
    }

    private func attributes(_ directory: Bool, _ size: Int64) -> SFTPFileAttributes {
        var result = SFTPFileAttributes(size: UInt64(max(0, size)))
        result.permissions = (directory ? 0o040500 : 0o100400) | (writable ? 0o200 : 0)
        return result
    }

    private func stat(_ name: String) throws -> SFTPFileAttributes {
        let relative = try path(name)
        if (try? store.folder(relative)) != nil { return attributes(true, 0) }
        let (_, size, _) = try store.read(relative)
        return attributes(false, Int64(size))
    }

    private func publish(_ bytes: Data, to name: String) throws {
        try store.checkRoom(for: name)
        guard try store.free() > FileStore.reserve + bytes.count else { throw FileIssue.capacity }
        let (parent, leaf) = try store.parent(name)
        defer { withExtendedLifetime(parent) {} }
        let dir = parent.fileDescriptor
        let staging = ".sftp-" + UUID().uuidString
        let fd = openat(dir, staging, O_CREAT | O_EXCL | O_NOFOLLOW | O_WRONLY, 0o600)
        guard fd >= 0 else { throw FileIssue.conflict }
        let output = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { _ = unlinkat(dir, staging, 0) }
        try output.write(contentsOf: bytes)
        try output.close()
        guard renameatx_np(dir, staging, dir, leaf, UInt32(RENAME_EXCL)) == 0 else { throw FileIssue.conflict }
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        requests += 1
        guard requests <= 4096, context.channel.isWritable else { context.close(promise: nil); return }
        let message = unwrapInboundIn(data)
        var id: UInt32 = 0
        func send(_ reply: SFTPMessage) {
            context.writeAndFlush(wrapOutboundOut(reply), promise: nil)
        }
        func status(_ code: SFTPStatusCode) {
            send(.status(.init(requestId: id, errorCode: code, message: code.debugDescription, languageTag: "en")))
        }
        func register(_ value: Open) throws {
            guard handles.count < 2 else { throw FileIssue.capacity }
            handles[next] = value
            send(.handle(.init(requestId: id, handle: ByteBuffer(integer: next))))
            next += 1
        }
        func index(_ handle: ByteBuffer) throws -> UInt32 {
            guard handle.readableBytes == 4, let number: UInt32 = handle.getInteger(at: handle.readerIndex),
                  handles[number] != nil else { throw FileIssue.invalid }
            return number
        }
        if !initialized {
            guard case .initialize(let request) = message, request.version == .v3 else { context.close(promise: nil); return }
            initialized = true
            send(.version(.init(version: .v3, extensionData: [])))
            return
        }
        do {
            switch message {
            case .realpath(let r):
                id = r.requestId
                let name = "/" + (try path(r.path))
                send(.name(.init(requestId: id, components: [.init(filename: name, longname: name, attributes: try stat(name))])))
            case .stat(let r):
                id = r.requestId
                send(.attributes(.init(requestId: id, attributes: try stat(r.path))))
            case .lstat(let r):
                id = r.requestId
                send(.attributes(.init(requestId: id, attributes: try stat(r.path))))
            case .fstat(let r):
                id = r.requestId
                guard case .read(_, let size) = handles[try index(r.handle)] else { throw FileIssue.invalid }
                send(.attributes(.init(requestId: id, attributes: attributes(false, Int64(size)))))
            case .opendir(let r):
                id = r.requestId
                try register(.directory(store.list(path(r.handle))[...]))
            case .readdir(let r):
                id = r.requestId
                let slot = try index(r.handle)
                guard case .directory(let entries) = handles[slot] else { throw FileIssue.invalid }
                guard !entries.isEmpty else { status(.eof); return }
                let batch = entries.prefix(32)
                handles[slot] = .directory(entries.dropFirst(batch.count))
                send(.name(.init(requestId: id, components: batch.map {
                    .init(filename: $0.name, longname: $0.name, attributes: attributes($0.dir, $0.size))
                })))
            case .openFile(let r):
                id = r.requestId
                let relative = try path(r.filePath)
                if r.pFlags == .read {
                    let (file, size, _) = try store.read(relative)
                    try register(.read(file, size))
                } else {
                    guard writable, r.pFlags.contains([.write, .create]), !r.pFlags.contains(.append),
                          !r.pFlags.contains(.read), (try? stat(relative)) == nil else { throw FileIssue.conflict }
                    try register(.upload(relative, Data()))
                }
            case .read(let r):
                id = r.requestId
                guard case .read(let file, let size) = handles[try index(r.handle)] else { throw FileIssue.invalid }
                guard r.offset < size else { status(.eof); return }
                let count = min(65536, Int(r.length), size - Int(r.offset))
                guard count > 0, count <= remaining else { throw FileIssue.capacity }
                remaining -= count
                try file.seek(toOffset: r.offset)
                guard let data = try file.read(upToCount: count), !data.isEmpty else { status(.eof); return }
                send(.data(.init(requestId: id, data: ByteBuffer(bytes: data))))
            case .write(let r):
                id = r.requestId
                let slot = try index(r.handle)
                guard case .upload(let name, var bytes) = handles.removeValue(forKey: slot),
                      bytes.count == r.offset, bytes.count + r.data.readableBytes <= 4 * 1024 * 1024,
                      r.data.readableBytes <= remaining else { throw FileIssue.capacity }
                remaining -= r.data.readableBytes
                bytes.append(contentsOf: r.data.readableBytesView)
                handles[slot] = .upload(name, bytes)
                status(.ok)
            case .closeFile(let r):
                id = r.requestId
                if case .upload(let name, let data) = handles.removeValue(forKey: try index(r.handle)) {
                    try publish(data, to: name)
                }
                status(.ok)
            case .mkdir(let r):
                id = r.requestId
                guard writable else { throw FileIssue.invalid }
                try store.change("mkdir", path: path(r.filePath), newName: nil)
                status(.ok)
            case .rename(let r):
                id = r.requestId
                let source = try path(r.oldPath), target = try path(r.newPath)
                let parts = target.components(separatedBy: "/")
                guard writable, r.flags == 0, source.components(separatedBy: "/").dropLast() == parts.dropLast() else { throw FileIssue.invalid }
                try store.change("rename", path: source, newName: parts.last)
                status(.ok)
            case .remove(let r):
                id = r.requestId
                guard writable else { throw FileIssue.invalid }
                let relative = try path(r.filename)
                _ = try store.read(relative)
                try store.change("delete", path: relative, newName: nil)
                status(.ok)
            case .rmdir(let r):
                id = r.requestId
                guard writable else { throw FileIssue.invalid }
                let relative = try path(r.filePath)
                _ = try store.folder(relative)
                try store.change("delete", path: relative, newName: nil)
                status(.ok)
            case .setstat(let r): id = r.requestId; status(.unsupportedOperation)
            case .fsetstat(let r): id = r.requestId; status(.unsupportedOperation)
            case .symlink(let r): id = r.requestId; status(.permissionDenied)
            case .readlink(let r): id = r.requestId; status(.permissionDenied)
            default: context.close(promise: nil)
            }
        } catch FileIssue.missing { status(.noSuchFile) }
        catch { status(.permissionDenied) }
    }
    func errorCaught(context: ChannelHandlerContext, error: Error) { context.close(promise: nil) }
}
