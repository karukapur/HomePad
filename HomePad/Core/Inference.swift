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
    private let model: MLModel
    nonisolated let info: Info

    static func load(url: URL?, cpuOnly: Bool) throws -> Inference {
        let started = ProcessInfo.processInfo.systemUptime
        guard let file = url ?? Bundle.module.url(forResource: "Linear", withExtension: "mlmodel", subdirectory: "Models"),
              file.pathExtension.lowercased() == "mlmodel" else { throw Failure.unsupported }
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let limit = 16 * 1024 * 1024
        guard let bytes = try handle.read(upToCount: limit+1), bytes.count <= limit else { throw Failure.tooLarge }
        let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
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

    private init(model: MLModel, info: Info) {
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
        let output = try model.prediction(from: MLDictionaryFeatureProvider(dictionary: inputs))
        try Task.checkCancellation()
        var values = [String: Double]()
        for key in info.outputs {
            guard let value = output.featureValue(for: key)?.doubleValue, value.isFinite else { throw Failure.unavailable }
            values[key] = value
        }
        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
        return try JSONSerialization.data(withJSONObject: ["outputs": values, "predictionMs": elapsed] as [String: Any])
    }
}
