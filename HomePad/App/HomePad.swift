import SwiftUI
import AVFoundation
import HomePadCore
import UniformTypeIdentifiers

@main struct HomePad: App {
    @StateObject private var service = DashboardService()
    var body: some Scene { WindowGroup { ControlPanel(service: service, scripts: service.scripts) } }
}

struct ControlPanel: View {
    @ObservedObject var service: DashboardService
    @ObservedObject var scripts: Scripts
    @State private var monitor = Monitor()
    @AppStorage("sampleInterval") private var interval = 5
    @StateObject private var wifi = WiFi()
    @Environment(\.scenePhase) private var phase
    @AppStorage("dashboardPort") private var port = "8800"
    @AppStorage("useUsernameAsPassword") private var simpleLogin = false
    @AppStorage("allowedClient") private var client = ""
    @State private var choosing = false
    @State private var showCode = false
    @State private var writable = false
    @State private var shareLabel = ""
    @State private var mode = false
    @State private var busy = false
    @State private var secret = ""
    @State private var message = ""

    @AppStorage("secureDashboard") private var secure = false
    @AppStorage("tunnelOnly") private var tunnelOnly = false
    @AppStorage("restoreDashboard") private var restore = false
    @AppStorage("wantedDashboard") private var wanted = false
    @State private var identity: SecIdentity?
    @State private var savedIdentity = false
    @State private var passphrase = ""
    @State private var importIdentity = false
    @State private var dbName = "notes"
    @State private var readOnly = true
    @State private var attempts = 0
    private var host: String? { secure && tunnelOnly ? wifi.tunnel : wifi.ip }

    private var spec: Listener? {
        guard let ip = host, let value = UInt16(port) else { return nil }
        return Listener(ip: ip, port: value, allowedClient: client.isEmpty ? nil : client, secure: secure)
    }
    private func share(_ folder: URL? = nil) {
        do {
            try service.enableFiles(folder: folder)
            writable = folder == nil
            shareLabel = folder.map { $0.lastPathComponent + " · Read only" } ?? "HomePad Files · Read and write"
            showCode = true
            message = ""
        } catch { message = "Could not share that folder. Try an available local folder." }
    }

    private func start() async {
        guard !busy, let spec, !secure || (identity != nil && !simpleLogin) else { return }
        busy = true
        message = ""
        defer { busy = false }
        guard phase == .active, spec == self.spec else { return }
        do {
            try await service.start(spec, password: simpleLogin ? DashboardService.username : Credentials.load(secure: secure), identity: identity, device: { [monitor] in monitor.device })
            if phase == .background || spec != self.spec { stop() }
        } catch { message = "Start failed. Check identity, Keychain, network access and port." }
    }

    private func stopManually() async {
        guard !busy, service.active != nil else { return }
        busy = true
        defer { busy = false }
        wanted = false
        await stop().value
    }

    @discardableResult private func stop() -> Task<Void, Never> {
        mode = false
        secret = ""
        UIApplication.shared.isIdleTimerDisabled = false
        return Task { await service.stop() }
    }

    @State private var logSource: Component?
    private var rows: [ServiceRow] {
        let permission = AVCaptureDevice.authorizationStatus(for: .video)
        return service.rows(permission == .denied || permission == .restricted)
    }

    private func serviceList(compact: Bool) -> some View {
        ServiceList(rows: rows, compact: compact, busy: busy, open: { selection = $0 }, logs: {
            logSource = $0
            selection = .logs
        }, stop: { item in
            switch item {
            case .dashboard: await stopManually()
            case .ssh: Task { await service.stopSSH() }
            case .files: Task { await service.disableFiles() }
            case .sites: Task { await service.stopWebsites() }
            case .database: service.disable(.database)
            case .camera: service.disable(.camera)
            case .scripts: service.scripts.disable()
            case .ai: service.disable(.generate); service.disable(.predict)
            case .cluster: service.disable(.node); service.disable(.worker)
            default: break
            }
        }, restart: {
            guard !busy else { return }
            busy = true
            await service.stop()
            busy = false
            if phase == .active { await start() }
        })
    }

    @State private var selection: Page? = .overview
    private var page: Page { selection ?? .overview }
    private var tls: Bool { service.active?.secure == true }

    private var serverActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) {
                serverDetails.frame(minWidth: 300, maxWidth: .infinity, alignment: .leading)
                serverControl.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 12) {
                serverDetails
                serverControl.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }.buttonStyle(.borderless)
    }

    private var serverDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let active = service.active {
                Label("Running · " + service.remoteStatus, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green).font(.headline)
                if let url = URL(string: active.url) {
                    HStack {
                        Text(verbatim: active.url).font(.callout.monospaced()).textSelection(.enabled)
                        Spacer()
                        Button { UIPasteboard.general.url = url } label: {
                            Image(systemName: "doc.on.doc").frame(width: 44, height: 44)
                        }.accessibilityLabel("Copy address")
                        ShareLink(item: url) {
                            Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
                        }.accessibilityLabel("Share address")
                    }
                }
            } else {
                Label(busy ? "Updating server…" : "Stopped", systemImage: "stop.circle").font(.headline)
                if spec == nil { Text("Check the network, approved client and port in Remote Access.") }
                else if secure && (identity == nil || simpleLogin) { Text("Import an identity and turn off the admin password shortcut.") }
            }
            HStack(spacing: 16) {
                if service.active != nil {
                    Button("Server mode") { mode = true }.frame(minHeight: 44)
                        .accessibilityHint("Keeps the display awake in the foreground")
                }
                if page != .remote { Button("Remote access") { selection = .remote }.frame(minHeight: 44) }
            }
            Group {
                if !(service.active?.secure ?? secure) { Text("Unencrypted HTTP · use only on isolated development Wi-Fi.") }
                if simpleLogin { Text("Weak browser password shortcut enabled in Security.") }
                if service.runningSites > 0 { Text("Websites are public on the LAN.") }
            }.foregroundStyle(.orange).font(.footnote)
        }
    }

    @ViewBuilder private var serverControl: some View {
        if service.active != nil {
            CircularHoldButton(title: "Stop server", icon: "stop.fill", style: .stop,
                               isExecuting: busy, trailingDial: true, confirmationAction: stopManually)
        } else {
            CircularHoldButton(title: "Start server", icon: "play.fill", style: .start,
                               isEnabled: spec != nil && (!secure || (!simpleLogin && identity != nil)),
                               isExecuting: busy, trailingDial: true) {
                guard service.active == nil, !busy else { return }
                wanted = true
                attempts = 0
                await start()
            }.id(spec?.url)
        }
    }

    @ViewBuilder private var remote: some View {
        Section("Dashboard service") {
            LabeledContent("Wi-Fi", value: wifi.ip ?? "Unavailable")
            Group {
                Toggle("HTTPS · one approved client", isOn: $secure)
                if secure {
                    if savedIdentity {
                        Label("Identity saved on this iPad", systemImage: "lock.shield")
                        CircularHoldButton(title: "Forget saved identity", icon: "trash", style: .stop) {
                            do {
                                try ServerIdentity.forget()
                                savedIdentity = false
                                identity = nil
                                wanted = false
                            } catch { message = "Unable to remove the saved identity." }
                        }
                    } else {
                        SecureField("PKCS#12 password", text: $passphrase)
                        Button(identity == nil ? "Import server identity" : "Replace server identity") { importIdentity = true }
                            .disabled(passphrase.isEmpty)
                            .fileImporter(isPresented: $importIdentity, allowedContentTypes: [.data]) { result in
                                defer { passphrase = "" }
                                do { identity = try ServerIdentity.load(result.get(), password: passphrase); message = "" }
                                catch { identity = nil; message = "Check your PKCS#12 file and password." }
                            }
                        if let identity {
                            Button("Remember identity on this iPad") {
                                do {
                                    try ServerIdentity.remember(identity)
                                    savedIdentity = true
                                } catch { message = "Could not save the identity in Keychain." }
                            }
                        }
                    }
                    Toggle("VPN address only", isOn: $tunnelOnly)
                    if tunnelOnly {
                        LabeledContent("Tunnel candidate", value: wifi.tunnel ?? "None")
                        Button("Refresh tunnel address") { wifi.refreshTunnel() }
                        Text("Connect both devices in the official Tailscale app. Match this address to your iPad there. Enter the other device’s tailnet IPv4 below. Restrict access in your tailnet policy. An address alone cannot verify Tailscale or reachability. Website publishing is LAN only.")
                    }
                    Text("Use a certificate trusted by your browser for this exact IP. Enter the approved client IPv4 below and turn off the admin password shortcut. Unsaved identities must be reimported after relaunch.")
                    Toggle("Restore wanted dashboard after identity import", isOn: $restore)
                }
            }.disabled(busy || service.active != nil)
            HStack {
                Text("Port")
                TextField("1024–65535", text: $port).keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing).disabled(busy || service.active != nil)
            }
            DisclosureGroup(client.isEmpty ? (secure ? "Dashboard access · client required" : "Dashboard access · Private LAN") : "Dashboard access · " + client) {
                TextField("Allowed client IPv4", text: $client)
                    .keyboardType(.decimalPad).autocorrectionDisabled()
                    .disabled(busy || service.active != nil)
                Text(secure ? "Enter the exact approved client address on the selected network. TLS and login are required." : "Enter your Mac’s Wi-Fi address to limit dashboard access to that address. Leave blank for the private LAN. Websites remain visible on the LAN.").foregroundStyle(.secondary)
            }
            serverActions
        }
        if tls { SSHControls(service: service) }
        else { Text("Restricted SSH and SFTP require a running HTTPS dashboard.") }
    }

    @ViewBuilder private var security: some View {
        Section("Browser login · admin") {
            Toggle("Use admin as password", isOn: $simpleLogin)
                .disabled(busy || service.active != nil)
                .onChange(of: simpleLogin) { _ in secret = "" }
            if simpleLogin {
                Text("Anyone who can reach the dashboard can guess this login. Use only on isolated Wi-Fi.").foregroundStyle(.orange)
            } else {
                Button(secret.isEmpty ? "Reveal password" : "Hide password") {
                    do { secret = secret.isEmpty ? try Credentials.load(secure: secure) : "" }
                    catch { message = "Keychain unavailable" }
                }
                if !secret.isEmpty && phase == .active { Text(secret).monospaced().textSelection(.enabled) }
                if service.active == nil {
                    Button("Generate new password") {
                        do { secret = try Credentials.load(rotate: true, secure: secure) }
                        catch { message = "Keychain unavailable" }
                    }.disabled(busy)
                }
            }
        }
        Section("Security events") {
            let events = service.events.filter(\.security)
            if events.isEmpty { Text("No retained security events") }
            ForEach(events.prefix(6)) { Text($0.line).font(.callout) }
        }
        Section("Exposure") {
            LabeledContent("Paired workers", value: String(service.workerCount))
            LabeledContent("SSH key", value: service.sshPort == nil ? "None active" : "One approved")
            Button("Manage workers") { selection = .cluster }
            Text(service.active?.url ?? "Dashboard stopped")
            Text(service.active?.allowedClient ?? "No active client restriction")
            if tls {
                Text("Certificate SHA-256")
                Text(service.certificateHash).font(.caption.monospaced()).textSelection(.enabled)
            }
            Text("Browser authentication is checked per request. Stop the server to revoke grants and close connections.")
            Button("Manage listeners and SSH keys") { selection = .remote }
            if service.active != nil {
                CircularHoldButton(title: "Stop server and revoke access", icon: "lock.fill", style: .stop,
                                   isExecuting: busy, confirmationAction: stopManually)
            }
        }
    }

    @ViewBuilder private var database: some View {
        Section("SQLite · encrypted storage") {
            if let code = service.codes[.database] {
                Text(dbName + (readOnly ? " · Read only" : " · Read and write"))
                if phase == .active { Text(code).monospaced() }
                DatabaseTools(server: service, grant: code, name: dbName, readOnly: readOnly).id(code)
                Button("Stop database access", role: .destructive) { service.disable(.database) }
            } else {
                TextField("Database name", text: $dbName).textInputAutocapitalization(.never).autocorrectionDisabled()
                Toggle("Read only", isOn: $readOnly)
                Text("Use 1–32 lowercase letters, digits or hyphens. Allow writes to create or restore a database. Backups require this device’s key.")
                Button("Allow database for 30 minutes") {
                    do {
                        let key = try Credentials.secret(service: "HomePad.database")
                        try service.enableDatabase(name: dbName, readOnly: readOnly, key: key)
                        message = ""
                    } catch { message = "Check the database name and Keychain." }
                }
            }
        }
    }

    @ViewBuilder private var storage: some View {
        if service.active != nil {
            Section("Personal NAS") {
                if let code = service.fileCode {
                    Text(shareLabel)
                    Button(showCode ? "Hide file code" : "Show file code") { showCode.toggle() }
                    if showCode && phase == .active {
                        Text(code).font(.title2.monospaced()).textSelection(.enabled)
                    }
                    Text("Enter this code in Files on the dashboard. Sharing stops after 30 minutes or when HomePad leaves the foreground.")
                    Button("Stop sharing", role: .destructive) { Task { await service.disableFiles() } }
                } else {
                    Text("HTTP exposes files and codes to network observers. Share test files only on isolated Wi-Fi. Anyone with the code and login can access the shared folder.")
                    Button("Share HomePad Files · Read and write") { share() }
                    Button("Choose folder · Read only") { choosing = true }
                }
            }
            if let grant = service.fileCode {
                HostedFiles(server: service, grant: grant, writable: writable).id(grant)
            }
            Section("Websites") {
                LabeledContent("Running sites", value: String(service.runningSites))
                Text("Use Share HomePad Files to manage sites from the dashboard. Running sites are visible to your local network without a password, even after file sharing ends.")
                Button("Stop all websites", role: .destructive) { Task { await service.stopWebsites() } }
                    .disabled(service.runningSites == 0)
            }
        } else { Text("Start the dashboard to share files or host websites.") }
    }

    @ViewBuilder private var details: some View {
        if !message.isEmpty { Text(message).foregroundStyle(.orange) }
        if page.requiresTLS && !tls {
            Section("HTTPS required") {
                Text("Import an identity, approve one client and start the secure dashboard.")
                Button("Configure remote access") { selection = .remote }
            }
        }
        switch page {
        case .overview:
            Section(UIDevice.current.name + " · HomePad " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")) {
                serverActions
            }
            Resources(monitor: monitor, server: service, path: wifi.connection, summary: true,
                      count: rows.filter(\.running).count, security: service.events.filter(\.security).count)
            serviceList(compact: true)
            Section("Recent activity") {
                if service.logs.isEmpty { Text("No recorded activity") }
                ForEach(service.events.prefix(5)) { Text($0.line).font(.callout) }
                Button("All events") { logSource = nil; selection = .logs }
            }
        case .services:
            if service.active == nil { Section("Dashboard") { serverActions } }
            serviceList(compact: false)
        case .monitor:
            Resources(monitor: monitor, server: service, path: wifi.connection)
        case .storage:
            DiskView(monitor: monitor)
            ManagedStorage()
            storage
        case .remote: remote
        case .security: security
        case .database:
            ManagedStorage(databasesOnly: true)
            if tls { database }
        case .linux:
            if service.guestState.isEmpty { Text("LinuxRunner is not included in this build.") }
            else if tls {
                Section("LinuxRunner · interpreter diagnostic") {
                    Text(service.guestState)
                    if service.guestState == "Idle" {
                        Button("Run fixed Linux guest once") { Task { await service.runGuestCheck() } }
                        Text("Checks Linux uname and PID 1. No shell or network. Relaunch HomePad to repeat.")
                    }
                }
            }
            Text("Single-use diagnostic only. No distribution, persistent filesystem, apps, services or terminal.")
        case .ai:
            LabeledContent("Core ML", value: "Scalar models")
            LabeledContent("MLX", value: DashboardService.mlxAvailable ? "Dense models" : "Not installed")
            LabeledContent("llama.cpp", value: DashboardService.ggufAvailable ? "GGUF" : "Not installed")
            Text("Compute preferences request acceleration. Actual hardware execution is unverified.")
            Text("Models are loaded temporarily. No persistent model library or per-model memory reading.")
            if tls {
                Workload(monitor: monitor, server: service, cluster: false)
                ModelControls(service: service)
            }
        case .cluster:
            Text(service.active?.url ?? "Local node offline")
            LabeledContent("Local model", value: service.codes[.predict] == nil ? "No scalar model" : "Loaded")
            LabeledContent("Processor cores", value: String(ProcessInfo.processInfo.processorCount))
            Text("Experimental scalar inference. Pairing checks the model and certificate. Availability is checked on request.")
            if tls {
                Workload(monitor: monitor, server: service, cluster: true)
                WorkerControls(service: service)
            }
        case .camera:
            LabeledContent("Permission", value: cameraPermission)
            Text("Viewer count unavailable. Access is restricted to the approved HTTPS client with the camera grant.")
            if tls { CameraControls(service: service) }
        case .scripts:
            if service.active != nil { ScriptControls(scripts: service.scripts, enable: service.enableScripts) }
            else { Text("Start the dashboard to enable MicroPython.") }
        case .logs: EmptyView()
        case .settings:
            Picker("Sample every", selection: $interval) {
                ForEach([2, 5, 10, 30], id: \.self) { Text("\($0) seconds") }
            }
            Text("HomePad runs in the foreground. Server mode keeps the display awake while serving.")
            Button("Connection and restoration settings") { selection = .remote }
            Button("Browser credentials") { selection = .security }
        }
    }

    private var cameraPermission: String {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return "Allowed"
        case .denied: return "Denied · change in Settings"
        case .restricted: return "Restricted"
        default: return "Not requested"
        }
    }

    private var navigation: some View {
        let activePages = Set(rows.filter(\.running).map { $0.id.page })
        return NavigationSplitView {
            List(selection: $selection) {
                ForEach(Page.groups, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.items, id: \.self) { item in
                            NavigationLink(value: item) {
                                Label(item.rawValue, systemImage: item.icon)
                                if activePages.contains(item) {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Active")
                                }
                            }
                        }
                    }
                }
            }.navigationTitle("HomePad")
        } detail: {
            if page == .logs {
                LogViewer(server: service, source: $logSource).navigationTitle(page.rawValue)
            } else {
                Form { details }.id(page).navigationTitle(page.rawValue)
            }
        }
    }

    var body: some View {
        Group {
            if mode {
                ServerDisplay(monitor: monitor, server: service, count: rows.filter(\.running).count, ip: wifi.ip, mode: $mode)
            } else {
                navigation
            }
        }
        .onChange(of: selection) { next in
            secret = ""
            showCode = false
            passphrase = ""
            message = ""
            if next != .logs { logSource = nil }
        }
        .safeAreaInset(edge: .top) {
            if service.cameraStarting || service.codes[.camera] != nil {
                Button { service.disable(.camera) } label: {
                    Label(service.cameraStarting ? "Cancel camera startup" : "Camera active · Stop now", systemImage: "video.fill")
                        .frame(maxWidth: .infinity).padding(10)
                }.background(Color.red).foregroundStyle(.white).bold()
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { share(folder) }
            else { message = "Could not open that folder." }
        }
        .task(id: "\(interval)-\(mode)-\(phase)-\(service.active?.url ?? "")") {
            if phase == .active { await monitor.sample(service, interval: mode ? 30 : max(2, interval)) }
        }
        .preferredColorScheme(mode ? .dark : nil)
        #if DEBUG
        .task {
            if CommandLine.arguments.contains("--check-native-services") {
                do {
                    try Credentials.checkStorage()
                    print("HomePad Keychain accessibility, rotation and deletion passed")
                    message = try await DeviceChecks.run()
                    print("HomePad checks · " + message)
                } catch {
                    message = "Native service checks failed"
                    print("HomePad checks failed · " + String(describing: type(of: error)))
                }
            }
        }
        #endif
        .onAppear {
                if identity == nil {
                    do {
                        identity = try ServerIdentity.remembered()
                        savedIdentity = identity != nil
                    } catch { message = "Unlock the iPad to access the saved identity." }
                }
                UIDevice.current.isBatteryMonitoringEnabled = true
                if CommandLine.arguments.contains("--use-username-as-password") { simpleLogin = true }
            }
        .onChange(of: client) { _ in wanted = false }
        .onChange(of: port) { _ in wanted = false }
        .onChange(of: tunnelOnly) { _ in wanted = false }
        .onChange(of: secure) { _ in secret = ""; wanted = false }
        .onChange(of: mode) { UIApplication.shared.isIdleTimerDisabled = $0 && service.active != nil }
        .onChange(of: service.active) { if $0 == nil { mode = false } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in monitor.pressure(); service.pressure() }
        .task(id: "\(busy)-\(secure)-\(restore)-\(wanted)-\(identity != nil)-\(phase)-\(spec?.url ?? "")-\(client)-\(service.active != nil)-\(attempts)") {
            guard !busy, secure, restore, wanted, identity != nil, !simpleLogin, phase == .active,
                  service.active == nil, spec != nil, attempts < 3 else { return }
            do { try await Task.sleep(for: .seconds(2 << attempts)) } catch { return }
            guard !busy, service.active == nil, !Task.isCancelled else { return }
            attempts += 1
            Task { await start() }
        }
        .onChange(of: host) { _ in if service.desired != nil { stop() } }
        .onChange(of: phase) {
            if $0 != .active { mode = false; secret = ""; showCode = false }
            if $0 == .background { service.disable(.camera); passphrase = ""; stop() }
        }
    }
}

private struct ScriptControls: View {
    @ObservedObject var scripts: Scripts
    let enable: () -> Void
    @Environment(\.scenePhase) private var phase
    @State private var reveal = false

    var body: some View {
        Section("Scripts") {
            if let code = scripts.code {
                LabeledContent("Interpreter", value: scripts.running ? "Running" : "Ready")
                if scripts.interval > 0 {
                    LabeledContent("Repeat", value: "Every \(scripts.interval) min")
                }
                if !scripts.lastResult.isEmpty {
                    LabeledContent("Last run", value: scripts.lastResult)
                }
                Button(reveal ? "Hide script code" : "Show script code") { reveal.toggle() }
                if reveal && phase == .active {
                    Text(code).font(.title2.monospaced()).textSelection(.enabled)
                }
                Text("Enter this code in Scripts on the dashboard. Leaving HomePad stops runs and clears history.")
                if scripts.running || scripts.interval > 0 {
                    Button("Stop run and schedule") { scripts.stop() }
                }
                Button("Turn off scripts", role: .destructive) { scripts.disable() }
            } else {
                Text("Anyone with the login and script code can run MicroPython on this iPad. HTTP exposes both codes. Use only trusted scripts on isolated Wi-Fi.")
                Button("Allow scripts for 30 minutes") { enable(); reveal = true }
            }
        }
        .onChange(of: phase) { if $0 != .active { reveal = false } }
    }
}

private struct CameraControls: View {
    @ObservedObject var service: DashboardService
    @State private var front = false
    @State private var hd = false
    @State private var fps = 3
    @State private var faces = false
    @Environment(\.scenePhase) private var phase
    var body: some View {
        Section("Camera · no audio or recording") {
            if service.cameraStarting || service.codes[.camera] != nil {
                Text("Requested · " + service.cameraSettings)
                if phase == .active, service.codes[.camera] != nil {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        if let data = service.preview, let image = UIImage(data: data) {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 300).accessibilityLabel("Local camera preview")
                        } else { Text("Waiting for a recent frame") }
                    }
                }
                Label(service.cameraStarting ? "Starting camera" : "Camera active", systemImage: "video.fill").foregroundStyle(.red)
                if phase == .active, let code = service.codes[.camera] { Text(code).monospaced() }
                Button("Stop camera", role: .destructive) { service.disable(.camera) }
            } else {
                Toggle("Front camera", isOn: $front)
                Toggle("720p instead of VGA", isOn: $hd)
                Toggle("Count faces locally with Vision", isOn: $faces)
                Picker("JPEG frames per second", selection: $fps) {
                    ForEach([1,3,5], id: \.self) { Text(String($0)) }
                }
                Text("Set orientation before starting. An approved viewer can save frames. Check Server logs if capture fails.")
                Button("Share live camera for 30 minutes") {
                    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
                    let orientation = AVCaptureVideoOrientation(rawValue: scene?.interfaceOrientation.rawValue ?? 1) ?? .portrait
                    Task { await service.enableCamera(front: front, hd: hd, fps: fps, faces: faces, orientation: orientation) }
                }
            }
        }
    }
}

private struct ModelControls: View {
    @ObservedObject var service: DashboardService
    @Environment(\.scenePhase) private var phase
    @State private var cpuOnly = true
    @State private var digest = ""
    @State private var contextSize = 512
    @State private var choosingModel = false
    var body: some View {
        Section("Local AI") {
            if service.modelLoading {
                Button("Cancel model load", role: .destructive) { service.disable(.predict); service.disable(.generate) }
            } else if let code = service.codes[.generate] {
                Text(service.modelSummary).font(.caption.monospaced()).textSelection(.enabled)
                Text(service.generationMetrics)
                if phase == .active { Text(code).monospaced() }
                if service.generating { Button("Cancel generation") { service.cancelGeneration() } }
                CircularHoldButton(title: "Unload and revoke access", icon: "eject.fill", style: .stop) {
                    service.disable(.generate)
                }.id(code)
            } else if let code = service.codes[.predict] {
                Text(service.modelSummary).font(.caption.monospaced()).textSelection(.enabled)
                if phase == .active { Text(code).monospaced() }
                CircularHoldButton(title: "Unload and revoke access", icon: "eject.fill", style: .stop) {
                    service.disable(.predict)
                }.id(code)
            } else {
                Toggle("CPU only", isOn: $cpuOnly)
                Text("Load one trusted .mlmodel with Double inputs and outputs, up to 16 MiB. Verify its source and license. Access expires after 30 minutes. Check Server logs if loading fails.")
                Button("Load linear regression demo") { Task { await service.loadModel(cpuOnly: cpuOnly) } }
                if DashboardService.mlxAvailable {
                    Text("Select a trusted .hpmlx dense model up to 1 MiB or run the MLX example. Turn off CPU only to request GPU execution.")
                    Button("Load MLX dense demo") { Task { await service.loadDenseDemo(cpuOnly: cpuOnly) } }
                }
                if DashboardService.ggufAvailable {
                    Text("For a trusted text-only GGUF, enter the publisher’s SHA-256 before selecting the file. Turn off CPU only to request Metal. Large models may exhaust memory.")
                    TextField("GGUF SHA-256", text: $digest).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Picker("GGUF context", selection: $contextSize) {
                        ForEach([512, 1024, 2048], id: \.self) { size in Text(String(size)).tag(size) }
                    }
                }
                Button("Select trusted model") { choosingModel = true }
                    .fileImporter(isPresented: $choosingModel, allowedContentTypes: [.data]) { result in
                        if case .success(let url) = result {
                            if DashboardService.ggufAvailable && url.pathExtension.lowercased() == "gguf" {
                                Task { await service.loadGGUF(url: url, sha256: digest, context: contextSize, cpuOnly: cpuOnly) }
                            } else {
                                Task { await service.loadModel(url: url, cpuOnly: cpuOnly) }
                            }
                        }
                    }
            }
        }
    }
}

private struct WorkerControls: View {
    @ObservedObject var service: DashboardService
    @Environment(\.scenePhase) private var phase
    @State private var ip = ""
    @State private var port = "8800"
    @State private var fingerprint = ""
    @State private var code = ""
    @State private var error = ""
    @State private var pairing = false

    var body: some View {
        Section("Cluster · manual connection") {
            if let worker = service.codes[.worker] {
                Text("Worker access enabled · share only with the coordinator")
                Text("Certificate SHA-256").font(.caption)
                Text(service.certificateHash).font(.caption.monospaced()).textSelection(.enabled)
                if phase == .active { Text(worker).monospaced() }
                Button("Revoke worker access", role: .destructive) { service.disable(.worker) }
            } else if service.codes[.predict] != nil {
                Button("Allow approved client to run this model") { service.allowWorkerAccess() }
            } else {
                Text("Load a model to act as a worker. Set the worker’s allowed HTTPS client to the coordinator IP.")
            }
            if let localCode = service.codes[.node] {
                Text("Round robin · \(service.workerCount) approved endpoints")
                ForEach(service.workerAddresses, id: \.self) { address in
                    CircularHoldButton(title: "Remove " + address, icon: "minus", style: .stop) {
                        service.removeWorker(address: address)
                    }
                }
                if !service.lastWorker.isEmpty { Text(service.lastWorker) }
                if phase == .active { Text(localCode).monospaced() }
                CircularHoldButton(title: "Remove all workers", icon: "person.2.slash", style: .stop) { service.disable(.node) }
            }
            if service.workerCount < 4 {
                DisclosureGroup("Connect a worker for 30 minutes") {
                    Text("Use the same model on all workers. Changing membership rotates the browser code. Requests cycle through approved workers.")
                    TextField("Worker IPv4", text: $ip).keyboardType(.decimalPad)
                    TextField("Port", text: $port).keyboardType(.numberPad)
                    TextField("SHA-256 from worker screen", text: $fingerprint)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Worker code", text: $code)
                    Button(pairing ? "Verifying…" : "Verify and connect") {
                        guard let port = UInt16(port) else { error = "Invalid port"; return }
                        pairing = true
                        error = ""
                        Task {
                            defer { pairing = false; code = "" }
                            do { try await service.connectWorker(ip: ip, port: port, hash: fingerprint, code: code) }
                            catch { self.error = "Check address, certificate, worker grant, model match and network." }
                        }
                    }.disabled(pairing)
                    if !error.isEmpty { Text(error).foregroundStyle(.orange) }
                }
            }
        }.onChange(of: phase) { if $0 == .background { code = "" } }
    }
}

private struct SSHControls: View {
    @ObservedObject var service: DashboardService
    @State private var key = ""
    @State private var commands = false
    @State private var files = false
    @State private var writable = false
    @AppStorage("sshPort") private var port = "2222"
    @State private var busy = false
    @State private var message = ""
    var body: some View {
        Section("Restricted SSH") {
            if let number = service.sshPort {
                Text("homepad · port \(String(number)) · host fingerprint")
                Text("SFTP · " + service.sftpMode)
                Text(service.hostFingerprint).font(.caption.monospaced()).textSelection(.enabled)
                Button("Revoke key and close sessions", role: .destructive) {
                    Task { await service.stopSSH() }
                }
            } else {
                Text("Use the approved HTTPS client address. Paste a public key, never a private key.")
                Toggle("Allow built-in commands", isOn: $commands)
                Toggle("Share private SFTP storage", isOn: $files)
                if files {
                    Toggle("Allow uploads, rename and delete", isOn: $writable)
                    Text("Separate from HomePad Files. Upload new files up to 4 MiB each. Changes persist.")
                }
                TextField("Port", text: $port).keyboardType(.numberPad)
                TextField("ssh-ed25519 …", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Authorize key for 30 minutes") {
                    guard let number = UInt16(port) else { message = "Invalid port"; return }
                    busy = true
                    message = ""
                    Task {
                        defer { busy = false }
                        do {
                            try await service.startSSH(port: number, authorizedKey: key, hostKey: Credentials.secret(service: "HomePad.ssh"), commands: commands, files: files, writable: writable)
                            key = ""
                        } catch { message = "Check Ed25519 public key, Keychain and port." }
                    }
                }.disabled(busy || key.isEmpty || (!commands && !files))
                if !message.isEmpty { Text(message).foregroundStyle(.orange) }
            }
        }
    }
}
