import SwiftUI
import HomePadCore
import Network
import Security

enum Credentials {
    static func load(rotate: Bool = false) throws -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "HomePad.dashboard", kSecAttrAccount as String: "admin"]
        var read = query
        read[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(read as CFDictionary, &result)
        if !rotate, status == errSecSuccess, let data = result as? Data {
            return data.base64EncodedString()
        }
        guard status == errSecItemNotFound || status == errSecSuccess else { throw CocoaError(.fileReadNoPermission) }
        var bytes = [UInt8](repeating: 0, count: 18)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw CocoaError(.fileWriteUnknown)
        }
        let attributes: [String: Any] = [kSecValueData as String: Data(bytes),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let saved = status == errSecSuccess
            ? SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            : SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        guard saved == errSecSuccess else { throw CocoaError(.fileWriteUnknown) }
        return Data(bytes).base64EncodedString()
    }
}

@MainActor func snapshot() -> Device {
    let pad = UIDevice.current
    let storage = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityKey])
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
        storageFreeMb: storage?.volumeAvailableCapacity.map { Int64($0 / 1048576) })
}

final class WiFi: ObservableObject {
    @Published private(set) var ip: String?
    private let monitor = NWPathMonitor(requiredInterfaceType: .wifi)
    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let address = Self.address(path)
            DispatchQueue.main.async { self?.ip = address }
        }
        monitor.start(queue: DispatchQueue(label: "HomePad.WiFi"))
    }
    deinit { monitor.cancel() }

    private static func address(_ path: NWPath) -> String? {
        guard path.status == .satisfied else { return nil }
        let names = path.availableInterfaces.filter { $0.type == .wifi }.map(\.name)
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return nil }
        defer { freeifaddrs(first) }
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            guard let addr = p.pointee.ifa_addr, addr.pointee.sa_family == AF_INET,
                  names.contains(String(cString: p.pointee.ifa_name)) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                return String(cString: host)
            }
        }
        return nil
    }
}
