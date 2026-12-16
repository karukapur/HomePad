import Foundation
#if canImport(PadDockLinux) && os(iOS) && !targetEnvironment(simulator)
import PadDockLinux
#endif

/// The linked kernel owns global state. Admit a single, fixed guest per app process.
enum LinuxGuest {
    #if canImport(PadDockLinux) && os(iOS) && !targetEnvironment(simulator)
    static let available = true
    static func run() async -> String {
        await Task.detached(priority: .utility) {
            let fm = FileManager.default
            let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            do {
                try fm.createDirectory(at: root, withIntermediateDirectories: false,
                                       attributes: [.protectionKey: FileProtectionType.complete])
                defer { try? fm.removeItem(at: root) }
                switch hp_linux_run(root.path) {
                case 42 << 8: return "Passed · Linux uname and PID 1 · guest exited"
                case -2: return "Already used · relaunch to run again"
                default: return "Guest failed · relaunch before retry"
                }
            } catch { return "Private guest directory unavailable" }
        }.value
    }
    #else
    static let available = false
    #endif
}
