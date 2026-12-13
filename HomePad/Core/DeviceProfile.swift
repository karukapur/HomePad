#if DEBUG && canImport(llama)
import Foundation
import Darwin
import os

extension DeviceChecks {
    private static func footprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? info.phys_footprint : 0
    }

    static func profile() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("HomePad-2e8040ce-profile.gguf")
        guard FileManager.default.fileExists(atPath: file.path) else { throw GGUF.Issue.unavailable }
        defer { try? FileManager.default.removeItem(at: file) }
        let hash = "2e8040ceae7815abe0dcb3540b9995eaa1fa0d2ca9e797d0a635ae4433c68c2d"
        let input = try CompletionInput.parse(Data(#"{"model":"local-gguf","prompt":"<|im_start|>user\nDescribe how to grow tomatoes in a garden in detail.<|im_end|>\n<|im_start|>assistant\n","max_tokens":64}"#.utf8))
        let log = OSLog(subsystem: "org.homepad.profile", category: .pointsOfInterest)
        let system = ProcessInfo.processInfo
        if CommandLine.arguments.contains("--wait-for-trace") { try await Task.sleep(for: .seconds(15)) }
        for cpu in [true, false] {
            let before = footprint(), start = system.systemUptime
            let initial = system.thermalState.rawValue
            let engine = try GGUF(url: file, digest: hash, cpu: cpu, context: 512)
            print("HPProfile cpu", cpu, "load", system.systemUptime - start, "before", before, "loaded", footprint(), "thermal", initial)
            for trial in 1...3 {
                let samples = Task.detached {
                    var peak: UInt64 = 0
                    while !Task.isCancelled {
                        peak = max(peak, footprint())
                        try? await Task.sleep(for: .milliseconds(20))
                    }
                    return peak
                }
                defer { samples.cancel() }
                os_signpost(.begin, log: log, name: "Decode", "cpuOnly %d", cpu ? 1 : 0)
                let result = try await engine.generate(input) { _ in }
                os_signpost(.end, log: log, name: "Decode")
                samples.cancel()
                guard let ms = result.firstMs, !result.text.isEmpty else { throw GGUF.Issue.failed }
                print("HPProfile trial", trial, "tokens", result.generated, "seconds", result.duration,
                      "firstMs", ms, "tps", Double(result.generated) / result.duration,
                      "peak", await samples.value, "thermal", system.thermalState.rawValue)
            }
        }
    }
}
#endif
