import Foundation
import CoreML
import CryptoKit

/// One local scalar model. No remote model loading or model-supplied plugins.
actor Inference {
    struct Info: Encodable {
        let name: String
        let sha256: String
        let compute: String
        let inputs: [String]
        let outputs: [String]
        let loadMs: Double
    }
    struct Query: Decodable { let inputs: [String: Double]? }
    enum Failure: Error { case unsupported, tooLarge, unavailable }
    private let model: MLModel?
    private let dense: DenseModel?
    private let cpu: Bool
    nonisolated let info: Info

    static func load(url: URL?, cpuOnly: Bool) throws -> Inference {
        let started = ProcessInfo.processInfo.systemUptime
        guard let file = url ?? Bundle.module.url(forResource: "Linear", withExtension: "mlmodel", subdirectory: "Models"),
              ["mlmodel", "hpmlx"].contains(file.pathExtension.lowercased()) else { throw Failure.unsupported }
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let isDense = file.pathExtension.lowercased() == "hpmlx"
        let limit = (isDense ? 1 : 16) * 1024 * 1024
        guard let bytes = try handle.read(upToCount: limit+1), bytes.count <= limit else { throw Failure.tooLarge }
        let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        if isDense {
            #if canImport(MLX)
            if #available(iOS 17, *) {
                let dense = try DenseModel.parse(bytes)
                _ = try dense.run(Dictionary(uniqueKeysWithValues: dense.inputs.map { ($0, 0.0) }), cpu: cpuOnly)
                let info = Info(name: "MLX dense", sha256: digest, compute: cpuOnly ? "CPU" : "GPU requested",
                                inputs: dense.inputs.sorted(), outputs: dense.outputs.sorted(),
                                loadMs: (ProcessInfo.processInfo.systemUptime - started) * 1000)
                return Inference(model: nil, info: info, dense: dense, cpu: cpuOnly)
            }
            #endif
            throw Failure.unsupported
        }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mlmodel")
        try bytes.write(to: temp, options: [.atomic, .completeFileProtection])
        defer { try? FileManager.default.removeItem(at: temp) }
        let compiled = try MLModel.compileModel(at: temp)
        defer { try? FileManager.default.removeItem(at: compiled) }
        let config = MLModelConfiguration()
        config.computeUnits = cpuOnly ? .cpuOnly : .all
        let model = try MLModel(contentsOf: compiled, configuration: config)
        let inputs = model.modelDescription.inputDescriptionsByName
        let outputs = model.modelDescription.outputDescriptionsByName
        for features in [inputs, outputs] {
            guard (1...64).contains(features.count),
                  features.allSatisfy({ $0.key.utf8.count <= 128 && $0.value.type == .double }) else { throw Failure.unsupported }
        }
        let info = Info(name: url == nil ? "Linear demo" : "Local model", sha256: digest, compute: cpuOnly ? "CPU only" : "All allowed",
                        inputs: inputs.keys.sorted(), outputs: outputs.keys.sorted(),
                        loadMs: (ProcessInfo.processInfo.systemUptime - started) * 1000)
        return Inference(model: model, info: info)
    }

    private init(model: MLModel?, info: Info, dense: DenseModel? = nil, cpu: Bool = true) {
        self.dense = dense
        self.cpu = cpu
        self.model = model
        self.info = info
    }

    func run(_ body: Data) throws -> Data {
        guard body.count <= 16384 else { throw Failure.tooLarge }
        let query = try JSONDecoder().decode(Query.self, from: body)
        guard let inputs = query.inputs else { return try JSONEncoder().encode(info) }
        guard inputs.keys.sorted() == info.inputs, inputs.values.allSatisfy(\.isFinite) else { throw Failure.unsupported }
        try Task.checkCancellation()
        let start = ProcessInfo.processInfo.systemUptime
        var values = [String: Double]()
        if let model {
            let output = try model.prediction(from: MLDictionaryFeatureProvider(dictionary: inputs))
            for key in info.outputs {
                guard let value = output.featureValue(for: key)?.doubleValue, value.isFinite else { throw Failure.unavailable }
                values[key] = value
            }
        } else {
            #if canImport(MLX)
            guard #available(iOS 17, *), let dense else { throw Failure.unavailable }
            values = try dense.run(inputs, cpu: cpu)
            #else
            throw Failure.unavailable
            #endif
        }
        try Task.checkCancellation()
        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
        return try JSONSerialization.data(withJSONObject: ["outputs": values, "predictionMs": elapsed] as [String: Any])
    }
}
