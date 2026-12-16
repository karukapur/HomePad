import Foundation
#if canImport(MLX)
import MLX
#endif

/// Data-only dense networks with row-major [input, output] kernels.
struct DenseModel: Decodable {
    struct Layer: Decodable {
        let weights: [Float]
        let bias: [Float]
    }
    let inputs: [String]
    let outputs: [String]
    let layers: [Layer]

    static func parse(_ bytes: Data) throws -> Self {
        guard bytes.count <= 1048576 else { throw Inference.Failure.tooLarge }
        let network = try JSONDecoder().decode(Self.self, from: bytes)
        for names in [network.inputs, network.outputs] {
            guard (1...64).contains(names.count), Set(names).count == names.count,
                  names.allSatisfy({ (1...64).contains($0.utf8.count) }) else { throw Inference.Failure.unsupported }
        }
        guard (1...8).contains(network.layers.count) else { throw Inference.Failure.unsupported }
        var width = network.inputs.count
        for layer in network.layers {
            guard (1...256).contains(layer.bias.count), layer.weights.count == width * layer.bias.count,
                  layer.weights.allSatisfy(\.isFinite), layer.bias.allSatisfy(\.isFinite) else { throw Inference.Failure.unsupported }
            width = layer.bias.count
        }
        guard width == network.outputs.count else { throw Inference.Failure.unsupported }
        return network
    }

    #if canImport(MLX)
    @available(iOS 17, *)
    func run(_ values: [String: Double], cpu: Bool) throws -> [String: Double] {
        let input = try inputs.map { key -> Float in
            guard let n = values[key], Float(n).isFinite else { throw Inference.Failure.unsupported }
            return Float(n)
        }
        return try MLX.Device.withDefaultDevice(cpu ? .cpu : .gpu) {
            var vector = MLXArray(input, [1, input.count])
            var width = input.count
            for (i, layer) in layers.enumerated() {
                try Task.checkCancellation()
                let weights = MLXArray(layer.weights, [width, layer.bias.count])
                vector = matmul(vector, weights) + MLXArray(layer.bias)
                if i + 1 < layers.count { vector = maximum(vector, Float(0)) }
                width = layer.bias.count
            }
            let result = vector.asArray(Float.self)
            guard result.count == outputs.count, result.allSatisfy(\.isFinite) else { throw Inference.Failure.unavailable }
            return Dictionary(uniqueKeysWithValues: zip(outputs, result.map(Double.init)))
        }
    }
    #endif
}

extension DashboardService {
    public static var mlxAvailable: Bool {
        #if canImport(MLX)
        if #available(iOS 17, *) { return true }
        #endif
        return false
    }
}
