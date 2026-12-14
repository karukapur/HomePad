import SwiftUI
import HomePadCore
import Network
import Security

enum Credentials {
    static func load(rotate: Bool = false, secure: Bool = false) throws -> String {
        try secret(service: secure ? "HomePad.https" : "HomePad.dashboard", count: 18, rotate: rotate).base64EncodedString()
    }

    static func secret(service: String, count: Int = 32, rotate: Bool = false) throws -> Data {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: "admin"]
        var read = query
        read[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(read as CFDictionary, &result)
        if !rotate, status == errSecSuccess, let data = result as? Data {
            return data
        }
        guard status == errSecItemNotFound || status == errSecSuccess else { throw CocoaError(.fileReadNoPermission) }
        var bytes = [UInt8](repeating: 0, count: count)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw CocoaError(.fileWriteUnknown)
        }
        let attributes: [String: Any] = [kSecValueData as String: Data(bytes),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let saved = status == errSecSuccess
            ? SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            : SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        guard saved == errSecSuccess else { throw CocoaError(.fileWriteUnknown) }
        return Data(bytes)
    }
}

@MainActor func snapshot(free: Int? = nil) -> Device {
    let pad = UIDevice.current
    let thermal: String
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: thermal = "Nominal"
    case .fair: thermal = "Fair"
    case .serious: thermal = "Serious"
    case .critical: thermal = "Critical"
    @unknown default: thermal = "Unknown"
    }
    return Device(model: pad.model, system: pad.systemName + " " + pad.systemVersion, thermal: thermal,
        battery: pad.batteryLevel < 0 ? nil : Int((pad.batteryLevel * 100).rounded()),
        charging: pad.batteryState == .unknown ? nil : pad.batteryState != .unplugged,
        storageFreeMb: free.map { Int64($0 / 1048576) })
}

final class WiFi: ObservableObject {
    @Published private(set) var ip: String?
    @Published private(set) var tunnel: String?
    @Published private(set) var connection = "Unknown"
    private let paths = NWPathMonitor()
    private let monitor = NWPathMonitor(requiredInterfaceType: .wifi)
    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let address = Self.address(path)
            DispatchQueue.main.async { self?.ip = address }
        }
        paths.pathUpdateHandler = { [weak self] path in
            let kind = path.usesInterfaceType(.wifi) ? "Wi-Fi" : path.usesInterfaceType(.cellular) ? "Cellular" :
                path.usesInterfaceType(.wiredEthernet) ? "Ethernet" : "Other"
            DispatchQueue.main.async {
                self?.connection = path.status == .satisfied ? kind : "Unavailable"
                self?.refreshTunnel()
            }
        }
        paths.start(queue: DispatchQueue(label: "HomePad.Path"))
        monitor.start(queue: DispatchQueue(label: "HomePad.WiFi"))
    }
    deinit { monitor.cancel(); paths.cancel() }

    func refreshTunnel() {
        tunnel = Self.address(nil)
    }

    private static func address(_ path: NWPath?) -> String? {
        guard path == nil || path?.status == .satisfied else { return nil }
        let names = path?.availableInterfaces.filter { $0.type == .wifi }.map(\.name)
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return nil }
        defer { freeifaddrs(first) }
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            guard let addr = p.pointee.ifa_addr, addr.pointee.sa_family == AF_INET,
                  names?.contains(String(cString: p.pointee.ifa_name)) ?? String(cString: p.pointee.ifa_name).hasPrefix("utun") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                let ip = String(cString: host)
                if path != nil || Listener.isSharedAddress(ip) { return ip }
            }
        }
        return nil
    }
}

enum ServerIdentity {
    static func load(_ url: URL, password: String) throws -> SecIdentity {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let bytes = try file.read(upToCount: 65537), bytes.count <= 65536,
              !password.isEmpty else { throw URLError(.cannotDecodeContentData) }
        var result: CFArray?
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        guard SecPKCS12Import(bytes as CFData, options, &result) == errSecSuccess,
              let entries = result as? [[String: Any]], let item = entries.first?[kSecImportItemIdentity as String],
              CFGetTypeID(item as CFTypeRef) == SecIdentityGetTypeID() else { throw URLError(.cannotDecodeContentData) }
        return item as! SecIdentity
    }
}

#if DEBUG
extension Credentials {
    /// Isolated fixture only. Never query the production service names.
    static func checkStorage() throws {
        let id = "HomePad.fixture." + UUID().uuidString
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: id, kSecAttrAccount as String: "admin"]
        defer { SecItemDelete(query as CFDictionary) }
        let initial = try secret(service: id)
        guard initial.count == 32, try secret(service: id) == initial,
              try secret(service: id, rotate: true) != initial else { throw CocoaError(.fileReadCorruptFile) }
        var read = query
        read[kSecReturnAttributes as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(read as CFDictionary, &result) == errSecSuccess,
              let attributes = result as? [String: Any],
              attributes[kSecAttrAccessible as String] as? String == (kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String),
              SecItemDelete(query as CFDictionary) == errSecSuccess,
              SecItemCopyMatching(read as CFDictionary, &result) == errSecItemNotFound else {
            throw CocoaError(.fileReadNoPermission)
        }
    }
}
#endif

// Store a SecIdentity rather than retaining the import password or bundle.
extension ServerIdentity {
    private static let savedLabel = "HomePad.server.identity.v1"

    static func remember(_ identity: SecIdentity) throws {
        let attributes: [String: Any] = [
            kSecValueRef as String: identity,
            kSecAttrLabel as String: savedLabel,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassIdentity, kSecAttrLabel as String: savedLabel]
    }

    static func remembered() throws -> SecIdentity? {
        var read = query
        read[kSecReturnRef as String] = true
        var item: CFTypeRef?
        let status = SecItemCopyMatching(read as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let item, CFGetTypeID(item) == SecIdentityGetTypeID() else {
            throw CocoaError(.fileReadNoPermission)
        }
        return (item as! SecIdentity)
    }

    static func forget() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw CocoaError(.fileWriteNoPermission)
        }
    }
}
