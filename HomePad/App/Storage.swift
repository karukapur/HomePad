import SwiftUI
import UniformTypeIdentifiers
import HomePadCore

private struct Export: FileDocument {
    static let readableContentTypes: [UTType] = [.data]
    let data: Data
    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadUnknown) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

private func readSelection(_ url: URL, limit: Int) async throws -> Data {
    try await Task.detached(priority: .utility) {
        guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { url.stopAccessingSecurityScopedResource() }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: limit + 1) ?? Data()
        guard data.count <= limit else { throw CocoaError(.fileReadTooLarge) }
        return data
    }.value
}

struct HostedFiles: View {
    let server: DashboardService
    let grant: String
    let writable: Bool
    @State private var folder = [String]()
    @State private var items = [HostedItem]()
    @State private var exporting = false
    @State private var importing = false
    @State private var name = ""
    @State private var output: Export?
    @State private var deletion: String?
    @State private var message = ""
    @State private var busy = false
    @State private var revision = 0
    @State private var limit = 50

    private func path(_ name: String) -> String { (folder + [name]).joined(separator: "/") }

    private func perform(_ work: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        message = ""
        Task { @MainActor in
            defer { busy = false }
            do { try await work() }
            catch { message = "Check access, file size and name. Uploads cannot overwrite files. Only empty folders can be deleted." }
        }
    }

    var body: some View {
        Section("Hosted files · /" + folder.joined(separator: "/")) {
            if !folder.isEmpty { Button("Up one folder") { folder.removeLast(); revision += 1 } }
            if writable { Button("Upload from Files") { importing = true } }
            Button("Refresh listing") { revision += 1 }
            Text("Native transfers up to 8 MiB. Use the browser for larger files.").font(.footnote)
            if !message.isEmpty { Text(message).foregroundStyle(.orange) }
            if items.isEmpty && message.isEmpty { Text("No files listed") }
            ForEach(items.prefix(limit)) { item in
                Menu {
                    if item.folder {
                        Button("Open") { folder.append(item.id); revision += 1 }
                    } else {
                        Button("Download to Files") {
                            perform {
                                let result = try await server.hosted(.export, path: path(item.id), grant: grant)
                                if let data = result.1 { name = item.id; output = Export(data); exporting = true }
                            }
                        }.disabled(item.size > 8388608)
                    }
                    if writable { Button("Delete", role: .destructive) { deletion = path(item.id) } }
                } label: {
                    LabeledContent {
                        if !item.folder { Text(bytes(Int(item.size))) }
                    } label: { Label(item.id, systemImage: item.folder ? "folder" : "doc") }
                }
            }
            if items.count > limit { Button("Show more") { limit += 50 } }
        }
        .disabled(busy)
        .task(id: revision) {
            items = []
            limit = 50
            do { items = try await server.hosted(.list, path: folder.joined(separator: "/"), grant: grant).0 }
            catch { message = "Unable to read this folder. Check sharing access." }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            guard case .success(let url) = result else { return }
            perform {
                let data = try await readSelection(url, limit: 8388608)
                _ = try await server.hosted(.add(data), path: path(url.lastPathComponent), grant: grant)
                revision += 1
            }
        }
        .fileExporter(isPresented: $exporting, document: output, contentType: .data, defaultFilename: name) { result in
            output = nil
            if case .failure = result { message = "Could not save file." }
        }
        .sheet(isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } })) {
            if let target = deletion {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Permanently delete this item?").font(.headline)
                    Text(target).font(.body.monospaced())
                    CircularHoldButton(title: "Delete permanently", icon: "trash", style: .stop,
                                       isEnabled: writable && !busy, accessibilityLabel: "Delete " + target) {
                        deletion = nil
                        perform { _ = try await server.hosted(.remove, path: target, grant: grant); revision += 1 }
                    }
                    Button("Cancel", role: .cancel) { deletion = nil }.frame(minHeight: 44)
                }.padding().presentationDetents([.medium, .large])
            }
        }
    }
}

struct DatabaseTools: View {
    let server: DashboardService
    let grant, name: String
    let readOnly: Bool
    @State private var exporting = false
    @State private var importing = false
    @State private var output: Export?
    @State private var message = ""
    @State private var busy = false

    private func run(_ action: DashboardService.DatabaseAction, from url: URL? = nil) {
        busy = true
        message = ""
        Task {
            defer { busy = false }
            do {
                var archive: Data?
                if let url { archive = try await readSelection(url, limit: 524316) }
                if let data = try await server.manage(action, grant: grant, archive: archive) {
                    output = Export(data)
                    exporting = true
                } else { message = action == .schema ? "Authenticated and read schema" : "Database saved" }
            } catch { message = "Check access and database name. Create requires a new name. Restore requires a matching backup and device key." }
        }
    }
    var body: some View {
        Group {
            if !readOnly { Button("Create database") { run(.create) } }
            Button("Check encrypted schema") { run(.schema) }
            Button("Export encrypted backup") { run(.backup) }
            if !readOnly {
                CircularHoldButton(title: "Replace " + name + " from backup", icon: "arrow.counterclockwise",
                                   style: .warning) { importing = true }
                    .id(name)
            }
            if !message.isEmpty { Text(message) }
        }.disabled(busy)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) {
            if case .success(let url) = $0 { run(.restore, from: url) }
        }
        .fileExporter(isPresented: $exporting, document: output, contentType: .data, defaultFilename: name + ".sealed") { result in
            output = nil
            if case .failure = result { message = "Backup export failed." }
        }
    }
}

struct ManagedStorage: View {
    var databasesOnly = false
    @State private var results: [String: Int]?
    @State private var refresh = 0
    @State private var failed = false
    var body: some View {
        Section(databasesOnly ? "Encrypted databases" : "HomePad data · logical sizes") {
            if let results {
                if results.isEmpty { Text("No databases found") }
                ForEach(results.keys.sorted(), id: \.self) { name in LabeledContent(name, value: bytes(results[name])) }
                if !databasesOnly {
                    LabeledContent("Listed data", value: bytes(results.values.reduce(0, +)))
                    Text("Excludes external folders, app bundle, caches and exported backups. Logical sizes may differ from disk allocation.").font(.footnote)
                }
            } else if failed { Text("Scan incomplete or over 10,000 entries.") }
            else { ProgressView() }
            Button("Refresh sizes") { refresh += 1 }
        }.task(id: refresh) {
            let only = databasesOnly
            let result = await Task.detached(priority: .utility) { Self.scan(only) }.value
            guard !Task.isCancelled else { return }
            results = result
            failed = result == nil
        }
    }

    nonisolated private static func scan(_ databasesOnly: Bool) -> [String: Int]? {
        let fm = FileManager.default
        guard let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        var totals = [String: Int]()
        var budget = 10000
        for name in databasesOnly ? ["Databases"] : ["Files", "SFTP", "Websites", "Databases"] {
            let root = base.appendingPathComponent("HomePad " + name)
            if !databasesOnly { totals[name] = 0 }
            guard fm.fileExists(atPath: root.path) else { continue }
            let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey]
            var error = false
            guard let files = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                errorHandler: { _, _ in error = true; return false }) else { return nil }
            for case let file as URL in files {
                budget -= 1
                guard budget >= 0, let v = try? file.resourceValues(forKeys: keys) else { return nil }
                guard v.isRegularFile == true, v.isSymbolicLink != true, let size = v.fileSize else { continue }
                if databasesOnly && file.pathExtension != "sealed" { continue }
                totals[databasesOnly ? file.deletingPathExtension().lastPathComponent : name, default: 0] += size
            }
            if error { return nil }
        }
        return totals
    }
}
