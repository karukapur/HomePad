import Foundation
import CryptoKit
import NIOCore
import NIOPosix
import NIOSSH

/// One foreground grant. Authentication, session and connection accounting
/// run on one NIO event loop. Shutdown closes accepted transports as well.
final class RestrictedSSH: NIOSSHServerUserAuthenticationDelegate, @unchecked Sendable {
    enum Failure: Error { case denied }
    private static let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
    private let loop = group.next()
    private let authorized: NIOSSHPublicKey
    private let host: NIOSSHPrivateKey
    private let peer: String
    private var listener: Channel?
    private var clients = [ObjectIdentifier: Channel]()
    private var budget = LoginBudget()
    private var revoked = false
    let storage: FileStore?
    let writable: Bool
    let commands: Bool
    let hostLine: String
    let fingerprint: String
    let event: @Sendable (String) -> Void
    let command: @Sendable (String) async -> String?

    init(key: Data, authorizedLine: String, peer: String, storage: FileStore? = nil, writable: Bool = false,
         commands: Bool = true, event: @escaping @Sendable (String) -> Void,
         command: @escaping @Sendable (String) async -> String?) throws {
        guard authorizedLine.utf8.count <= 1024, authorizedLine.hasPrefix("ssh-ed25519 "),
              !authorizedLine.contains(where: { $0.isNewline }) else { throw Failure.denied }
        authorized = try NIOSSHPublicKey(openSSHPublicKey: authorizedLine)
        host = try NIOSSHPrivateKey(ed25519Key: Curve25519.Signing.PrivateKey(rawRepresentation: key))
        hostLine = String(openSSHPublicKey: host.publicKey)
        guard let encoded = hostLine.split(separator: " ").last,
              let blob = Data(base64Encoded: String(encoded)) else { throw Failure.denied }
        fingerprint = "SHA256:" + Data(SHA256.hash(data: blob)).base64EncodedString().replacingOccurrences(of: "=", with: "")
        self.storage = storage
        self.writable = writable
        self.commands = commands
        self.peer = peer
        self.command = command
        self.event = event
    }

    var supportedAuthenticationMethods: NIOSSHAvailableUserAuthenticationMethods { .publicKey }
    func requestReceived(request: NIOSSHUserAuthenticationRequest, responsePromise: EventLoopPromise<NIOSSHUserAuthenticationOutcome>) {
        loop.preconditionInEventLoop()
        guard !revoked, case let .publicKey(candidate) = request.request else {
            responsePromise.succeed(.failure)
            return
        }
        let valid = request.username == "homepad" && candidate.publicKey == authorized
        let permitted = budget.check(peer: peer, valid: valid, now: ProcessInfo.processInfo.systemUptime)
        if !valid && permitted { event("SSH key rejected") }
        responsePromise.succeed(valid && permitted ? .success : .failure)
    }

    func start(ip: String, port: UInt16) async throws {
        let channel = try await ServerBootstrap(group: loop)
            .serverChannelOption(ChannelOptions.backlog, value: 4)
            .childChannelInitializer { [self] channel in
                loop.makeCompletedFuture {
                    guard !self.revoked, self.clients.count < 4, channel.remoteAddress?.ipAddress == self.peer else {
                        throw Failure.denied
                    }
                    let id = ObjectIdentifier(channel)
                    self.clients[id] = channel
                    let timeout = self.loop.scheduleTask(in: .seconds(60)) { channel.close(promise: nil) }
                    channel.closeFuture.whenComplete { _ in
                        timeout.cancel()
                        self.clients[id] = nil
                    }
                    var config = SSHServerConfiguration(hostKeys: [self.host], userAuthDelegate: self)
                    config.maxAuthAttempts = 6
                    let session = SessionLimit()
                    let handler = NIOSSHHandler(role: .server(config), allocator: channel.allocator) { child, type in
                        child.eventLoop.makeCompletedFuture {
                            guard case .session = type, !self.revoked, !session.used else { throw Failure.denied }
                            session.used = true
                            self.event("SSH session opened")
                            child.closeFuture.whenComplete { _ in self.event("SSH session closed") }
                            try child.pipeline.syncOperations.addHandler(CommandHandler(server: self))
                        }
                    }
                    try channel.pipeline.syncOperations.addHandlers([handler, SSHCloseOnError()])
                }
            }.bind(host: ip, port: Int(port)).get()
        try await loop.submit { [self] in
            guard !revoked else { channel.close(promise: nil); throw Failure.denied }
            listener = channel
        }.get()
    }

    func stop() async {
        let channels = try? await loop.submit { [self] in
            revoked = true
            let all = Array(clients.values) + [listener].compactMap { $0 }
            listener = nil
            for channel in all { channel.close(promise: nil) }
            return all
        }.get()
        for channel in channels ?? [] { try? await channel.closeFuture.get() }
    }
}

private final class SessionLimit: @unchecked Sendable { var used = false }

private final class SSHCloseOnError: ChannelInboundHandler {
    typealias InboundIn = Any
    func errorCaught(context: ChannelHandlerContext, error: Error) { context.close(promise: nil) }
}

private final class CommandHandler: ChannelInboundHandler {
    typealias InboundIn = SSHChannelData
    let server: RestrictedSSH
    var used = false
    private var transferring = false
    init(server: RestrictedSSH) { self.server = server }

    func handlerAdded(context: ChannelHandlerContext) {
        context.channel.setOption(ChannelOptions.allowRemoteHalfClosure, value: true).whenFailure { _ in
            context.close(promise: nil)
        }
    }

    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        let channel = context.channel
        if let state = event as? ChannelEvent, case .inputClosed = state, transferring {
            channel.triggerUserOutboundEvent(SSHChannelRequestEvent.ExitStatus(exitStatus: 0)).whenComplete { _ in
                channel.close(promise: nil)
            }
            return
        }
        if let variable = event as? SSHChannelRequestEvent.EnvironmentRequest {
            if variable.wantReply { channel.triggerUserOutboundEvent(ChannelFailureEvent(), promise: nil) }
            return
        }
        if let request = event as? SSHChannelRequestEvent.SubsystemRequest, !used,
           request.subsystem == "sftp", let storage = server.storage {
            used = true
            transferring = true
            do {
                try channel.pipeline.syncOperations.addHandlers([
                    SSHChannelDataUnwrapper(), SSHOutboundChannelDataWrapper(),
                    ByteToMessageHandler(SFTPMessageParser()), MessageToByteHandler(SFTPMessageSerializer()),
                    SFTPStorage(store: storage, writable: server.writable)
                ])
                if request.wantReply { channel.triggerUserOutboundEvent(ChannelSuccessEvent(), promise: nil) }
            } catch { channel.close(promise: nil) }
            return
        }
        guard server.commands, let request = event as? SSHChannelRequestEvent.ExecRequest, !used, request.command.utf8.count <= 1024 else {
            if event is ChannelEvent { return }
            channel.triggerUserOutboundEvent(ChannelFailureEvent()).whenComplete { _ in channel.close(promise: nil) }
            return
        }
        used = true
        if request.wantReply { channel.triggerUserOutboundEvent(ChannelSuccessEvent(), promise: nil) }
        Task { [server] in
            let result = await server.command(request.command)
            do {
                let buffer = channel.allocator.buffer(string: (result ?? "Command denied") + "\n")
                try await channel.writeAndFlush(SSHChannelData(type: .channel, data: .byteBuffer(buffer)))
                try await channel.triggerUserOutboundEvent(SSHChannelRequestEvent.ExitStatus(exitStatus: result == nil ? 126 : 0)).get()
            } catch {}
            channel.close(promise: nil)
        }
    }
}
