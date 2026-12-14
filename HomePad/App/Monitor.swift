import SwiftUI
import Charts
import HomePadCore

func bytes(_ n: Int?) -> String {
    n.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) } ?? "Unavailable"
}

struct Volume {
    let total, free: Int
    static func read() async -> Self? {
        await Task.detached(priority: .utility) {
            let root = URL(fileURLWithPath: NSHomeDirectory())
            let v = try? root.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeTotalCapacityKey])
            guard let total = v?.volumeTotalCapacity, let free = v?.volumeAvailableCapacity,
                  total > 0, (0...total).contains(free) else { return nil as Volume? }
            return Volume(total: total, free: free)
        }.value
    }
}

@MainActor final class Monitor: ObservableObject {
    private(set) var history = History()
    private(set) var volume: Volume?
    private var checked = -60.0
    private(set) var warning: Date?
    var device: Device { snapshot(free: volume?.free) }
    var battery: String {
        guard let level = device.battery else { return "Unavailable" }
        let states: [UIDevice.BatteryState: String] = [.charging: "Charging", .full: "Full", .unplugged: "Unplugged"]
        return "\(level)% · " + (states[UIDevice.current.batteryState] ?? "Unknown")
    }
    func pressure() { warning = Date(); objectWillChange.send() }

    private var active: Listener?
    func sample(_ server: DashboardService, interval: Int) async {
        if active != server.active { history = History(); active = server.active }
        while !Task.isCancelled {
            let time = ProcessInfo.processInfo.systemUptime
            if time - checked >= 60 {
                let result = await Volume.read()
                guard !Task.isCancelled else { return }
                volume = result
                checked = time
            }
            let reading = await Task.detached(priority: .utility) { ProcessReading.read() }.value
            guard !Task.isCancelled else { return }
            let point = Observation(reading, server.traffic, thermal: device.thermal, after: history.values.last)
            history.append(point)
            objectWillChange.send()
            do { try await Task.sleep(for: .seconds(interval)) } catch { return }
        }
    }
}

struct DiskView: View {
    @ObservedObject var monitor: Monitor
    var body: some View {
        Section("Data volume") {
            if let disk = monitor.volume {
                let used = disk.total - disk.free
                let fraction = Double(used) / Double(disk.total)
                ViewThatFits {
                    HStack(spacing: 24) { ring(fraction); legend(disk) }
                    VStack { ring(fraction); legend(disk) }
                }
            } else { Text("Volume capacity unavailable") }
        }
    }
    private func ring(_ fraction: Double) -> some View {
        ZStack {
            Circle().stroke(.secondary.opacity(0.18), lineWidth: 13)
            Circle().trim(from: 0, to: fraction).stroke(Color.accentColor, lineWidth: 13).rotationEffect(.degrees(-90))
            Text(fraction.formatted(.percent.precision(.fractionLength(0)))).bold().minimumScaleFactor(0.5)
        }.frame(width: 92, height: 92).padding(8).accessibilityLabel("Used " + fraction.formatted(.percent))
    }
    private func legend(_ disk: Volume) -> some View {
        VStack(spacing: 8) {
            LabeledContent("Estimated used", value: bytes(disk.total - disk.free))
            LabeledContent("Available", value: bytes(disk.free))
            LabeledContent("Capacity", value: bytes(disk.total))
        }
    }
}

struct MetricTile: View {
    let title, value, icon: String
    init(_ title: String, _ value: String, _ icon: String) {
        self.title = title
        self.value = value
        self.icon = icon
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.subheadline).foregroundStyle(.secondary)
            Text(value).font(.headline).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .combine)
    }
}

struct Resources: View {
    @ObservedObject var monitor: Monitor
    let server: DashboardService
    let path: String
    var summary = false
    var count = 0
    var security = 0
    @State private var range = 300

    var body: some View {
        let last = monitor.history.values.last
        let cutoff = (last?.process.time ?? 0) - Double(range)
        let data = monitor.history.values.filter { range == 0 || $0.process.time >= cutoff }
        Section {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 156), spacing: 12)], spacing: 12) {
                if summary {
                    MetricTile("Active services", String(count), "server.rack")
                    MetricTile("Uptime", server.duration, "clock")
                    MetricTile("Free storage", bytes(monitor.volume?.free), "externaldrive")
                    MetricTile("Security events", String(security) + " retained", "lock.shield")
                }
                MetricTile("Battery", monitor.battery, "battery.75")
                MetricTile("Thermal", monitor.device.thermal, "thermometer")
                MetricTile("HTTPS sockets", server.traffic.connections.map(String.init) ?? "Unavailable", "network")
                MetricTile("Memory warning", monitor.warning?.formatted(date: .omitted, time: .shortened) ?? "None observed", "memorychip")
            }
            if ["Serious", "Critical"].contains(monitor.device.thermal) {
                Label("High thermal pressure · pause intensive tasks", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
            if let battery = monitor.device.battery, battery <= 20, monitor.device.charging == false {
                Label("Low battery · connect power", systemImage: "battery.25").foregroundStyle(.orange)
            }
        }
        Section(summary ? "Last 5 minutes" : "History") {
            if !summary {
                Picker("Range", selection: $range) {
                    Text("5 min").tag(300)
                    Text("15 min").tag(900)
                    Text("1 hour").tag(3600)
                    Text("Session").tag(0)
                }.pickerStyle(.segmented)
                Text("Up to 1,920 samples since the latest start or stop.").font(.footnote)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 24)], spacing: 24) {
                graph("Process CPU", "%", data, \.cpu, .blue)
                graph("Footprint", "MiB", data, \.memory, .purple)
                if server.active?.secure == true {
                    graph("HTTPS inbound", "KiB/s", data, \.download, .teal)
                    graph("HTTPS outbound", "KiB/s", data, \.upload, .indigo)
                }
                if !summary {
                    graph("Dashboard", "requests/s", data, \.requests, .blue)
                    graph("Local AI", "jobs/s", data, \.inferences, .purple)
                }
            }
            if server.active?.secure != true { Text("Throughput requires an active HTTPS relay.").foregroundStyle(.secondary) }
            if !summary {
                DisclosureGroup("Thermal changes") {
                    ForEach(data.indices.filter { $0 == 0 || data[$0].thermal != data[$0 - 1].thermal }, id: \.self) { i in
                        LabeledContent(data[i].thermal, value: data[i].date.formatted(date: .omitted, time: .standard))
                    }
                }
            }
        }
        DiskView(monitor: monitor)
        if !summary {
            Section("HomePad process") {
                LabeledContent("Peak sampled footprint", value: bytes(monitor.history.peak.map(Int.init)))
                LabeledContent("Estimated app headroom", value: bytes(last?.process.headroom))
                LabeledContent("Physical memory", value: bytes(Int(ProcessInfo.processInfo.physicalMemory)))
                Text("CPU is normalized across \(ProcessInfo.processInfo.processorCount) logical cores. Device-wide CPU and used memory are unavailable. Memory warnings are events, not a continuous pressure reading.").font(.footnote)
            }
            Section("Dashboard traffic") {
                LabeledContent("Network path", value: path)
                LabeledContent("Requests", value: String(server.traffic.requests))
                LabeledContent("HTTPS received", value: bytes(server.traffic.received))
                LabeledContent("HTTPS sent", value: bytes(server.traffic.sent))
                LabeledContent("Local inferences completed", value: String(server.traffic.inferences))
                Text("HTTPS relay bytes exclude TLS overhead. HTTP, SSH and device-wide byte and socket counts are unavailable.").font(.footnote)
            }
        }
    }

    private func graph(_ name: String, _ unit: String, _ points: [Observation],
                       _ key: KeyPath<Observation, Double?>, _ color: Color) -> some View {
        let values = points.compactMap { $0[keyPath: key] }
        return VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.headline)
            if let current = points.last?[keyPath: key], let peak = values.max() {
                Text(String(format: "%.2f %@ · peak %.2f", current, unit, peak)).font(.caption.monospacedDigit())
                if values.count > 1 {
                    Chart(points) { point in
                        if let v = point[keyPath: key] {
                            LineMark(x: .value("Time", point.date), y: .value(unit, v)).foregroundStyle(color)
                        }
                    }.chartXAxis(.hidden).frame(height: 96).accessibilityLabel(name)
                    HStack {
                        if let first = points.first(where: { $0[keyPath: key] != nil }), let last = points.last {
                            Text(first.date, format: .dateTime.hour().minute().second())
                            Spacer()
                            Text(last.date, format: .dateTime.hour().minute().second())
                        }
                    }.font(.caption2).foregroundStyle(.secondary)
                } else { Text("Waiting for next sample…").foregroundStyle(.secondary) }
            } else { Text(points.count < 2 ? "Collecting samples…" : "Unavailable").foregroundStyle(.secondary) }
        }
    }
}

extension DashboardService {
    var duration: String {
        guard active != nil else { return "Stopped" }
        return Duration.seconds(uptime).formatted(.time(pattern: .hourMinuteSecond))
    }
}

struct Workload: View {
    @ObservedObject var monitor: Monitor
    let server: DashboardService
    let cluster: Bool

    var body: some View {
        Section("Local resources") {
            LabeledContent(cluster ? "Remote job in flight" : "Active inference",
                           value: (cluster ? server.dispatching : server.inferenceActive) ? "Yes" : "No")
            LabeledContent("App headroom", value: bytes(monitor.history.values.last?.process.headroom))
            LabeledContent("Thermal state", value: monitor.device.thermal)
        }
    }
}
