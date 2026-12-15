import SwiftUI
import HomePadCore

enum Component: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard", ssh = "SSH and SFTP", files = "File sharing", sites = "Websites"
    case database = "SQLite", ai = "Local AI", scripts = "Scripts", linux = "Linux diagnostic"
    case camera = "Camera", cluster = "Cluster", security = "Security", system = "System"
    var id: Self { self }
    var page: Page {
        switch self {
        case .dashboard, .ssh: return .remote
        case .files, .sites: return .storage
        case .database: return .database
        case .ai: return .ai
        case .scripts: return .scripts
        case .linux: return .linux
        case .camera: return .camera
        case .cluster: return .cluster
        case .security: return .security
        case .system: return .monitor
        }
    }
    var experimental: Bool { [.linux, .camera, .cluster, .ssh].contains(self) }
}

struct Event: Identifiable {
    let id: Int
    let line: String
    let source: Component
    let severity: String
    var security: Bool { source == .security || source == .ssh || line.contains("enabled") || line.contains("disabled") }
    init(index: Int, line: String) {
        id = index
        self.line = line
        let text = line.lowercased()
        let sources: [(String, Component)] = [
            ("ssh", .ssh), ("authentication", .security), ("login", .security), ("memory pressure", .system),
            ("camera", .camera), ("sqlite", .database), ("linux", .linux), ("file", .files),
            ("worker", .cluster), ("remote inference", .cluster), ("script", .scripts), ("website", .sites),
            ("model", .ai), ("gguf", .ai), ("core ml", .ai)
        ]
        source = sources.first { text.contains($0.0) }?.1 ?? .dashboard
        if ["failed", "timed out", "interrupted", "unavailable"].contains(where: text.contains) { severity = "Error" }
        else if ["pressure", "limited", "rejected", "heat", "listener ended"].contains(where: text.contains) { severity = "Warning" }
        else { severity = "Info" }
    }
}

extension DashboardService {
    var events: [Event] { logs.enumerated().map { Event(index: $0.offset, line: $0.element) } }
    var remoteStatus: String {
        guard let active else { return "Offline" }
        if active.ip == "127.0.0.1" { return "Loopback only" }
        return Listener.isSharedAddress(active.ip) ? "Tunnel bound · reachability unverified" : "LAN only"
    }
}

struct LogViewer: View {
    @ObservedObject var server: DashboardService
    @Binding var source: Component?
    @State private var severity = "All"
    @State private var query = ""
    @State private var follow = true

    var body: some View {
        let rows = server.events.filter {
            (source == nil || $0.source == source) && (severity == "All" || $0.severity == severity)
                && (query.isEmpty || $0.line.localizedCaseInsensitiveContains(query))
        }
        ScrollViewReader { proxy in
            List {
                Section("Last 80 events") {
                    Picker("Service", selection: $source) {
                        Text("All").tag(nil as Component?)
                        ForEach(Component.allCases) { Text($0.rawValue).tag(Optional($0)) }
                    }
                    Picker("Severity", selection: $severity) {
                        ForEach(["All", "Info", "Warning", "Error"], id: \.self) { Text($0) }
                    }
                    Toggle("Follow newest", isOn: $follow)
                    if !rows.isEmpty {
                        ShareLink(item: rows.map { $0.severity + " · " + $0.line }.joined(separator: "\n")) {
                            Label("Export filtered diagnostics", systemImage: "square.and.arrow.up")
                        }
                    }
                }.id("filters")
                if rows.isEmpty { Text("No matching events").foregroundStyle(.secondary) }
                ForEach(rows) { event in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.source.rawValue + " · " + event.severity).font(.caption)
                            .foregroundStyle(event.severity == "Error" ? Color.red : event.severity == "Warning" ? .orange : .secondary)
                        Text(event.line).font(.callout.monospaced()).textSelection(.enabled)
                    }.contextMenu { Button("Copy entry") { UIPasteboard.general.string = event.line } }
                }
            }.searchable(text: $query, prompt: "Search events")
                .onChange(of: rows.first?.line) { _ in if follow { proxy.scrollTo("filters", anchor: .top) } }
        }
    }
}

struct ServiceRow: Identifiable {
    let id: Component
    let group, backend, detail: String
    let running: Bool
    let endpoint: String
    let blocked: String?
    let failed: Bool
    var state: String { running ? "Running" : failed ? "Failed" : blocked != nil ? "Unavailable" : "Stopped" }
    var color: Color { running ? .green : failed ? .red : blocked != nil ? .orange : .secondary }
}

extension DashboardService {
    func rows(_ denied: Bool) -> [ServiceRow] {
        let web = active == nil ? "Start dashboard" : nil
        let secure = active?.secure == true ? nil : "Requires HTTPS"
        let url = active?.url ?? ""
        let recent = events
        func row(_ id: Component, _ group: String, _ backend: String, _ description: String, _ on: Bool,
                 _ path: String, _ blocked: String? = nil) -> ServiceRow {
            ServiceRow(id: id, group: group, backend: backend, detail: description, running: on,
                       endpoint: on ? path : "", blocked: blocked,
                       failed: recent.first { $0.source == id }?.severity == "Error")
        }
        let gguf = codes[.generate] != nil
        let ai = gguf ? "llama.cpp" : modelSummary.hasPrefix("MLX") ? "MLX" : "Core ML"
        return [
            row(.dashboard, "Networking", "FlyingFox", active?.secure == true ? "HTTPS · one approved client" : "Browser administration", active != nil, url),
            row(.ssh, "Networking", "SwiftNIO SSH", "Restricted commands · SFTP " + sftpMode, sshPort != nil,
                (active?.ip ?? "") + ":" + String(sshPort ?? 0), secure),
            row(.files, "File and storage", "FileStore", "Temporary folder grant", fileCode != nil, url + "/api/files/", web),
            row(.sites, "File and storage", "FlyingFox", "\(runningSites) client-restricted sites · manage in browser", runningSites > 0, "Per-site ports", web),
            row(.database, "Databases", "SQLite", "Encrypted record access", codes[.database] != nil, url + "/api/v1/database", secure),
            row(.ai, "AI and computation", ai, modelLoading ? "Loading model" : inferenceActive ? "Inference in progress" : "One trusted model",
                gguf || codes[.predict] != nil, url + (gguf ? "/v1/completions" : "/api/v1/predict"), secure),
            row(.scripts, "AI and computation", "built-in commands", scripts.running ? "Executing" : "Command access", scripts.code != nil, url + "/api/scripts", web),
            row(.linux, "Linux applications", "LinuxRunner", guestState.isEmpty ? "Fixed guest only" : guestState,
                guestState == "Running", "Local", guestState.isEmpty ? "Runtime absent" : guestState == "Idle" ? secure : "Single use"),
            row(.camera, "Multimedia", "AVFoundation", cameraStarting ? "Starting" : "JPEG stream", codes[.camera] != nil,
                url + "/api/v1/camera", denied ? "Permission denied or restricted" : secure),
            row(.cluster, "Clustering", "HTTPS", "\(workerCount) paired · " + (codes[.worker] == nil ? "Coordinator" : "Worker enabled"),
                codes[.node] != nil || codes[.worker] != nil, url + "/api/v1/" + (codes[.worker] == nil ? "node" : "worker"), secure)
        ]
    }
}

struct ServiceList: View {
    let rows: [ServiceRow]
    var compact = false
    let busy: Bool
    let open: (Page) -> Void
    let logs: (Component) -> Void
    let stop: (Component) async -> Void
    let restart: () async -> Void
    @State private var filter = "All"
    var body: some View {
        let visible = rows.filter { compact ? $0.running : filter == "All" || filter == $0.state || (filter == "Experimental" && $0.id.experimental) }
        Section(compact ? "Active services" : "Status") {
            if !compact {
                Picker("Show", selection: $filter) {
                    ForEach(["All", "Running", "Stopped", "Unavailable", "Experimental", "Failed"], id: \.self) { Text($0) }
                }
                Text("Running includes ready grants. Health reflects local state and recorded errors. Reachability is unverified. Restarting the dashboard revokes grants.").font(.footnote)
            }
            if visible.isEmpty { Text(compact ? "No active services" : "No matching services").foregroundStyle(.secondary) }
        }
        ForEach(visible) { item in
            VStack(alignment: .leading, spacing: 8) {
                if !compact { Text(item.group + (item.id.experimental ? " · Experimental" : "")).font(.caption).foregroundStyle(.secondary) }
                Label(item.id.rawValue + " · " + item.backend, systemImage: item.id.page.icon).font(.headline)
                Text(item.state + (item.running ? "" : item.blocked.map { " · " + $0 } ?? "")).foregroundStyle(item.color)
                if !compact { Text(item.detail).font(.subheadline) }
                if !item.endpoint.isEmpty { Text(item.endpoint).font(.caption.monospaced()).textSelection(.enabled) }
                HStack {
                    Button("Manage") { open(item.id.page) }
                    if !compact { Button("Logs") { logs(item.id) } }
                    if item.running && ![.linux, .dashboard, .ai, .cluster].contains(item.id) {
                        Menu("Actions") {
                            Button("Stop and revoke", role: .destructive) { Task { await stop(item.id) } }
                        }
                    }
                }.buttonStyle(.borderless).frame(minHeight: 44)
                if item.running && item.id == .dashboard {
                    DisclosureGroup("Server actions") {
                        CircularHoldButton(title: "Restart and revoke grants", icon: "arrow.clockwise",
                                           style: .warning, isExecuting: busy) { await restart() }
                        CircularHoldButton(title: "Stop and revoke", icon: "stop.fill",
                                           style: .stop, isExecuting: busy) { await stop(.dashboard) }
                    }
                } else if item.running && (item.id == .ai || item.id == .cluster) {
                    CircularHoldButton(title: item.id == .ai ? "Unload and revoke access" : "Disconnect cluster",
                                       icon: "minus", style: .stop) { await stop(item.id) }
                }
            }
        }
    }
}

struct ServerDisplay: View {
    @ObservedObject var monitor: Monitor
    let server: DashboardService
    let count: Int
    let ip: String?
    @Binding var mode: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Label(server.active == nil ? "Stopped" : "HomePad running", systemImage: "server.rack").font(.title.bold())
                Text(server.duration).font(.largeTitle.monospacedDigit())
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200))], spacing: 12) {
                    MetricTile("Services", String(count), "server.rack")
                    MetricTile("Local Wi-Fi", ip ?? "Unavailable", "wifi")
                    MetricTile("Remote access", server.remoteStatus, "network")
                    MetricTile("Power", monitor.battery, "battery.75")
                    MetricTile("Thermal", monitor.device.thermal, "thermometer")
                }
                if server.active?.secure == false { Text("Unencrypted HTTP · trusted development LAN only").foregroundStyle(.orange) }
                if server.runningSites > 0 { Text("Client-restricted websites active").foregroundStyle(.orange) }
                if let issue = server.events.first(where: { $0.severity != "Info" }) { Text("Last warning · " + issue.line).foregroundStyle(.orange) }
                Text("Keep HomePad in the foreground.").foregroundStyle(.secondary)
                Button("Return to management") { mode = false }.buttonStyle(.borderedProminent).controlSize(.large)
            }.frame(maxWidth: 740).padding(32)
        }.frame(maxWidth: .infinity).background(Color.black.ignoresSafeArea())
    }
}
