#if os(macOS)
import XCTest
import CryptoKit
@testable import HomePadCore

final class SSHTests: XCTestCase {
    func testStandardClient() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        func run(_ executable: String, _ args: [String]) throws -> (Int32, String) {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/" + executable)
            process.currentDirectoryURL = root
            process.arguments = args
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(decoding: data, as: UTF8.self))
        }
        for name in ["good", "other"] {
            XCTAssertEqual(try run("ssh-keygen", ["-q","-t","ed25519","-N","","-f",name]).0, 0)
        }
        let line = try String(contentsOf: root.appendingPathComponent("good.pub"), encoding: .utf8).trimmingCharacters(in: .newlines)
        let host = Curve25519.Signing.PrivateKey().rawRepresentation
        let directory = root.appendingPathComponent("data")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        let store = try FileStore(directory: directory)
        let server = try RestrictedSSH(key: host, authorizedLine: line, peer: "127.0.0.1", storage: store, writable: true, event: { _ in }) {
            $0 == "help" ? "HomePad commands" : nil
        }
        let port = UInt16.random(in: 31000...45000)
        try await server.start(ip: "127.0.0.1", port: port)
        let known = root.appendingPathComponent("known")
        try "[127.0.0.1]:\(port) \(server.hostLine)\n".write(to: known, atomically: true, encoding: .utf8)
        XCTAssertTrue(try run("ssh-keygen", ["-lf", known.path]).1.contains(server.fingerprint))
        func ssh(_ key: String, _ command: String) throws -> (Int32, String) {
            try run("ssh", ["-F","/dev/null","-o","BatchMode=yes","-o","IdentitiesOnly=yes","-o","IdentityAgent=none",
                            "-o","ConnectTimeout=3","-o","StrictHostKeyChecking=yes","-o","UserKnownHostsFile=" + known.path,
                            "-i",root.appendingPathComponent(key).path,"-p",String(port),"homepad@127.0.0.1",command])
        }
        let allowed = try ssh("good", "help")
        XCTAssertEqual(allowed.0, 0, allowed.1)
        XCTAssertTrue(allowed.1.contains("HomePad commands"))
        XCTAssertEqual(try ssh("good", "unsupported").0, 126)
        XCTAssertNotEqual(try ssh("other", "help").0, 0)
        let options = ["-F","/dev/null","-o","BatchMode=yes","-o","IdentitiesOnly=yes","-o","IdentityAgent=none",
                       "-o","ConnectTimeout=3","-o","StrictHostKeyChecking=yes","-o","UserKnownHostsFile=" + known.path,
                       "-i",root.appendingPathComponent("good").path,"-P",String(port)]
        func sftp(_ commands: String) throws -> (Int32, String) {
            try (commands + "\n").write(to: root.appendingPathComponent("batch"), atomically: true, encoding: .utf8)
            return try run("sftp", options + ["-b", "batch", "homepad@127.0.0.1"])
        }
        let sample = Data(repeating: 45, count: 131079)
        try sample.write(to: root.appendingPathComponent("input"))
        let transfer = try sftp("mkdir demo\nput input demo/test\nls demo\nrename demo/test demo/new\nget demo/new output")
        XCTAssertEqual(transfer.0, 0, transfer.1)
        XCTAssertEqual(try Data(contentsOf: root.appendingPathComponent("output")), sample)
        let copy = try run("scp", options + ["homepad@127.0.0.1:/demo/new","copy"])
        XCTAssertEqual(copy.0, 0, copy.1)
        XCTAssertEqual(try Data(contentsOf: root.appendingPathComponent("copy")), sample)
        try FileManager.default.createSymbolicLink(at: directory.appendingPathComponent("link"), withDestinationURL: root)
        XCTAssertNotEqual(try sftp("get link/input bad").0, 0)
        XCTAssertNotEqual(try sftp("get ../input bad").0, 0)
        XCTAssertEqual(try sftp("rm demo/new\nrmdir demo").0, 0)
        await server.stop()
        XCTAssertNotEqual(try ssh("good", "help").0, 0)
        let readOnly = try RestrictedSSH(key: host, authorizedLine: line, peer: "127.0.0.1", storage: store,
                                         commands: false, event: { _ in }, command: { _ in nil })
        try await readOnly.start(ip: "127.0.0.1", port: port)
        XCTAssertEqual(try sftp("ls").0, 0)
        XCTAssertNotEqual(try sftp("mkdir denied").0, 0)
        XCTAssertNotEqual(try ssh("good", "help").0, 0)
        await readOnly.stop()
    }
}
#endif
