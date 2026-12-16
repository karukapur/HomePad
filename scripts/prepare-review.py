"""Inject a local-only review into a fresh, disposable Git export."""
from pathlib import Path
import subprocess, tempfile
root = Path(__file__).resolve().parents[1]
(root / ".build").mkdir(exist_ok=True)
stage = Path(tempfile.mkdtemp(dir=root / ".build", prefix="review-"))
subprocess.run(["tar", "-xf", "-", "-C", stage], check=True, input=subprocess.check_output(
    ["git", "archive", "HEAD", "PadDock", "PadDock.xcodeproj", "Package.swift", "Package.resolved"], cwd=root))
core = stage / "PadDock/Core/Inference.swift"
with core.open("a") as f:
    f.write(r'''
public enum ReviewWork {
    public static func measure() async throws -> String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let key = SymmetricKey(size: .bits256)
        func db(_ body: String) async throws {
            _ = try await Database(dir).execute(Data(body.utf8), name: "check", readOnly: false, secret: key)
        }
        try await db(#"{"action":"create"}"#)
        let t = ProcessInfo.processInfo.systemUptime
        for _ in 0..<100 { try await db(#"{"action":"put","records":{"probe":"fixture"}}"#) }
        let elapsed = ProcessInfo.processInfo.systemUptime - t
        let model = try Inference.load(url: nil, cpuOnly: true)
        let start = ProcessInfo.processInfo.systemUptime
        var result = Data()
        for _ in 0..<100 { result = try await model.run(Data(#"{"inputs":{"x":7}}"#.utf8)) }
        let duration = ProcessInfo.processInfo.systemUptime - start
        guard let json = try JSONSerialization.jsonObject(with: result) as? [String: Any],
              let values = json["outputs"] as? [String: Double], let y = values["y"], abs(y - 15) < 0.1
        else { throw Inference.Failure.unavailable }
        return "DB100 \(elapsed) CoreML100 \(duration) loadMs \(model.info.loadMs) x=7 y=\(y)"
    }
}
''')
app = stage / "PadDock/App/PadDock.swift"
source = app.read_text()
i = source.index("        .preferredColorScheme")
j = source.index("        .onChange(of: client)", i)
source = source[:i] + r'''
        .task {
            guard !ReviewOnce.started else { return }
            ReviewOnce.started = true
            try? await Task.sleep(for: .seconds(2))
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let window = scene.keyWindow else { return }
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("hp-preview-check")
            try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            @MainActor func save(_ name: String) async {
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled, scene.activationState == .foregroundActive, service.codes.isEmpty,
                      service.fileCode == nil, secret.isEmpty, service.scripts.code == nil else { return }
                let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                    window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                }
                try? image.pngData()?.write(to: root.appendingPathComponent(name + ".png"))
            }
            let p = ProcessInfo.processInfo
            func now() -> Double { ProcessInfo.processInfo.systemUptime }
            let listener = Listener(ip: "127.0.0.1", port: 18767, allowedClient: "127.0.0.1")!
            let password = UUID().uuidString
            let session = URLSession(configuration: .ephemeral)
            @Sendable func fetch() async throws {
                var r = URLRequest(url: URL(string: listener.url + "/api/status")!, timeoutInterval: 4)
                r.setValue("Basic " + Data("admin:\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
                let (data, response) = try await session.data(for: r)
                guard (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty else { throw URLError(.badServerResponse) }
            }
            var report = "\(p.operatingSystemVersionString) RAM \(p.physicalMemory) thermal \(p.thermalState.rawValue)"
            do {
                let start = now()
                try await service.start(listener, password: password, device: { [monitor] in monitor.device })
                try await fetch()
                report += " ready \(now()-start)"
                try await Task.sleep(for: .seconds(5))
                report += " idle \(String(describing: ProcessReading.read().footprint))"
                for width in [1,4] {
                    let t = now()
                    for _ in 0..<(100/width) {
                        try await withThrowingTaskGroup(of: Void.self) { group in
                            for _ in 0..<width { group.addTask { try await fetch() } }
                            try await group.waitForAll()
                        }
                    }
                    report += " 100x width \(width) \(now()-t)"
                }
                let t = now()
                for _ in 0..<10000 { _ = ProcessReading.read() }
                report += " reads \(now()-t) "
                let workload = try await ReviewWork.measure()
                report += workload
                await save("overview")
                selection = .services
                await save("services")
                selection = .monitor
                await save("monitor")
                selection = .security
                await save("security")
                selection = .storage
                await save("storage")
                selection = .ai
                try await Task.sleep(for: .seconds(0.5))
                message = "Developer check · Core ML CPU · " + String(workload.split(separator: " ").suffix(2).joined(separator: " "))
                await save("prediction")
                selection = .overview
                let restart = now()
                await service.stop()
                try await service.start(listener, password: password, device: { [monitor] in monitor.device })
                try await fetch()
                report += " restart \(now()-restart) elapsed \(now()-start) thermal \(p.thermalState.rawValue)"
            } catch { report += " FAILED \(type(of: error))" }
            await service.stop()
            session.invalidateAndCancel()
            try? report.write(to: root.appendingPathComponent("results.txt"), atomically: true, encoding: .utf8)
        }
''' + source[j:]
source = source.replace("guard !busy, secure, restore,", "guard !ReviewOnce.started, !busy, secure, restore,")
source = source.replace('@AppStorage("restoreDashboard")', '@State')
app.write_text(source + "\n@MainActor enum ReviewOnce { static var started = false }\n")
print(stage)
