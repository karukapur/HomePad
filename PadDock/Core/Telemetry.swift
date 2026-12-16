import Foundation
import Darwin
import os

public struct ProcessReading: Sendable {
    public let time: Double
    public let seconds: Double?
    public let footprint: UInt64?
    public let headroom: Int?

    public static func read() -> Self {
        var usage = rusage()
        func seconds(_ value: timeval) -> Double { Double(value.tv_sec) + Double(value.tv_usec) / 1e6 }
        let cpu = getrusage(RUSAGE_SELF, &usage) == 0 ? seconds(usage.ru_utime) + seconds(usage.ru_stime) : nil
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        #if os(iOS)
        let remaining: Int? = os_proc_available_memory()
        #else
        let remaining: Int? = nil
        #endif
        return Self(time: ProcessInfo.processInfo.systemUptime, seconds: cpu,
                    footprint: status == KERN_SUCCESS ? info.phys_footprint : nil, headroom: remaining)
    }

    public func percent(since old: Self, cores: Int) -> Double? {
        guard let seconds, let previous = old.seconds, seconds >= previous, time > old.time, cores > 0 else { return nil }
        return min(100, 100 * (seconds - previous) / (time - old.time) / Double(cores))
    }
}

public struct Traffic: Sendable {
    public let requests, inferences: Int
    public let connections, received, sent: Int?
}

public struct Observation: Identifiable, Sendable {
    public let id = UUID()
    public let date = Date()
    public let process: ProcessReading
    public let traffic: Traffic
    public let thermal: String
    public let cpu, download, upload, requests, inferences: Double?
    public var memory: Double? { process.footprint.map { Double($0) / 1048576 } }

    public init(_ reading: ProcessReading, _ counts: Traffic, thermal: String, after old: Self?) {
        process = reading
        traffic = counts
        self.thermal = thermal
        cpu = old.flatMap { reading.percent(since: $0.process, cores: ProcessInfo.processInfo.processorCount) }
        func rate(_ value: Int?, _ previous: Int?) -> Double? {
            guard let old, let value, let previous, value >= previous, reading.time > old.process.time else { return nil }
            return Double(value - previous) / (reading.time - old.process.time)
        }
        download = rate(counts.received, old?.traffic.received).map { $0 / 1024 }
        upload = rate(counts.sent, old?.traffic.sent).map { $0 / 1024 }
        requests = rate(counts.requests, old?.traffic.requests)
        inferences = rate(counts.inferences, old?.traffic.inferences)
    }
}

public struct History {
    public init() {}
    public private(set) var values = [Observation]()
    public private(set) var peak: UInt64?
    public mutating func append(_ sample: Observation) {
        if let bytes = sample.process.footprint { peak = max(bytes, peak ?? 0) }
        values.append(sample)
        // Amortize compaction. Retain at least an hour at the fastest 2 s cadence.
        if values.count > 1920 { values.removeFirst(120) }
    }
}
