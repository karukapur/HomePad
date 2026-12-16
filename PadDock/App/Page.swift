enum Page: String {
    case overview = "Overview", services = "Services", monitor = "System Monitor"
    case storage = "Storage and Files", remote = "Remote Access", database = "Databases", linux = "Linux Runtime"
    case ai = "Local AI", cluster = "Cluster", camera = "Camera", scripts = "Scripts"
    case security = "Security", logs = "Logs and Diagnostics", settings = "Settings"

    static let groups: [(title: String, items: [Page])] = [
        ("General", [.overview, .services, .monitor]),
        ("Infrastructure", [.storage, .remote, .database, .linux]),
        ("Compute", [.ai, .cluster, .camera, .scripts]),
        ("Administration", [.security, .logs, .settings])
    ]
    static let destinations = groups[1].items + groups[2].items
    var requiresTLS: Bool { [.ai, .cluster, .camera, .database, .linux].contains(self) }
    var icon: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .services: return "server.rack"
        case .monitor: return "waveform.path.ecg"
        case .storage: return "externaldrive"
        case .remote: return "network"
        case .database: return "cylinder.split.1x2"
        case .linux: return "terminal"
        case .ai: return "cpu"
        case .cluster: return "point.3.connected.trianglepath.dotted"
        case .camera: return "video"
        case .scripts: return "chevron.left.forwardslash.chevron.right"
        case .security: return "lock.shield"
        case .logs: return "list.bullet.rectangle"
        case .settings: return "gearshape"
        }
    }
}
