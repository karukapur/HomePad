import Foundation
import CryptoKit
#if canImport(llama)
import llama
#endif

struct CompletionInput: Decodable, Sendable {
    let model: String
    let prompt: String
    let max_tokens: Int?
    let temperature: Double?
    let stream: Bool?
    var count: Int { max_tokens ?? 32 }

    static func parse(_ data: Data) throws -> CompletionInput {
        guard data.count <= 16384, let fields = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(fields.keys).isSubset(of: ["model", "prompt", "max_tokens", "temperature", "stream"]) else { throw GGUF.Issue.invalid }
        let input = try JSONDecoder().decode(Self.self, from: data)
        guard input.model == "local-gguf", (1...8192).contains(input.prompt.utf8.count), !input.prompt.utf8.contains(0),
              (1...256).contains(input.count), (0...2).contains(input.temperature ?? 0) else { throw GGUF.Issue.invalid }
        return input
    }
}

actor GGUF {
    enum Issue: Error { case invalid, unavailable, limit, failed }
    struct Result {
        let text: String
        let promptCount: Int
        let generated: Int
        let reason: String
        let firstMs: Double?
        let duration: Double
    }
    nonisolated let summary: String

    #if canImport(llama)
    private static let initialized: Void = {
        llama_log_set({ _, _, _ in }, nil)
        llama_backend_init()
    }()
    private let model: OpaquePointer
    private let capacity: Int
    private let cpu: Bool

    init(url: URL, digest: String, cpu: Bool, context: Int) throws {
        guard url.pathExtension.lowercased() == "gguf", digest.utf8.count == 64,
              digest.allSatisfy(\.isHexDigit), [512,1024,2048].contains(context) else { throw Issue.invalid }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".gguf")
        try Data().write(to: staging, options: [.withoutOverwriting, .completeFileProtection])
        defer { try? FileManager.default.removeItem(at: staging) }
        let output = try FileHandle(forWritingTo: staging)
        defer { try? output.close() }
        let free = try staging.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity ?? 0
        let limit = min((ProcessReading.read().headroom ?? Int.max) / 2, 768 * 1048576, Int(ProcessInfo.processInfo.physicalMemory / 8), free - 256 * 1048576)
        var size = 0, hash = SHA256()
        while let part = try handle.read(upToCount: 1048576), !part.isEmpty {
            try Task.checkCancellation()
            size += part.count
            guard size <= limit else { throw Issue.limit }
            hash.update(data: part)
            try output.write(contentsOf: part)
        }
        try output.close()
        guard size > 0, hash.finalize().map({ String(format: "%02x", $0) }).joined() == digest.lowercased() else { throw Issue.invalid }
        _ = Self.initialized
        guard cpu || llama_supports_gpu_offload() else { throw Issue.unavailable }
        var params = llama_model_default_params()
        params.n_gpu_layers = cpu ? 0 : -1
        params.check_tensors = true
        params.progress_callback = { _, _ in !Task.isCancelled }
        guard let pointer = llama_model_load_from_file(staging.path, params) else { throw Issue.failed }
        guard [LLAMA_ROPE_TYPE_NONE, LLAMA_ROPE_TYPE_NORM, LLAMA_ROPE_TYPE_NEOX].contains(llama_model_rope_type(pointer)),
              llama_model_has_decoder(pointer), !llama_model_has_encoder(pointer),
              llama_model_n_ctx_train(pointer) >= context, llama_model_n_layer(pointer) <= 64,
              llama_model_n_embd(pointer) <= 4096 else {
            llama_model_free(pointer)
            throw Issue.invalid
        }
        model = pointer
        capacity = context
        self.cpu = cpu
        summary = "GGUF · " + (cpu ? "CPU" : "Metal requested") + " · context " + String(context)
    }

    deinit { llama_model_free(model) }

    func generate(_ input: CompletionInput, emit: @Sendable (String) throws -> Void) throws -> Result {
        let start = ProcessInfo.processInfo.systemUptime
        try Task.checkCancellation()
        guard let vocab = llama_model_get_vocab(model) else { throw Issue.invalid }
        var tokens = [llama_token](repeating: 0, count: capacity)
        let n = llama_tokenize(vocab, input.prompt, Int32(input.prompt.utf8.count), &tokens, Int32(capacity), true, false)
        guard n > 0, Int(n) + input.count <= capacity else { throw Issue.limit }
        var params = llama_context_default_params()
        params.n_ctx = UInt32(capacity)
        params.n_batch = UInt32(capacity)
        params.n_threads = 2
        params.n_threads_batch = 2
        params.offload_kqv = !cpu
        params.op_offload = !cpu
        guard let context = llama_init_from_model(model, params) else { throw Issue.failed }
        defer { llama_free(context) }
        llama_set_abort_callback(context, { _ in Task.isCancelled }, nil)
        guard let batch = llama_batch_ext_init(context) else { throw Issue.failed }
        defer { llama_batch_ext_free(batch) }
        guard let sampler = llama_sampler_chain_init(llama_sampler_chain_default_params()) else { throw Issue.failed }
        defer { llama_sampler_free(sampler) }
        if let temperature = input.temperature, temperature > 0 {
            llama_sampler_chain_add(sampler, llama_sampler_init_temp(Float(temperature)))
            llama_sampler_chain_add(sampler, llama_sampler_init_dist(UInt32.random(in: 0..<UInt32.max)))
        } else { llama_sampler_chain_add(sampler, llama_sampler_init_greedy()) }

        var position: Int32 = 0
        func add(_ token: llama_token) throws {
            let index = llama_batch_ext_add_token(batch, 0, token)
            guard index >= 0, llama_batch_ext_set_pos(batch, index, &position) else { throw Issue.failed }
            position += 1
        }
        for token in tokens.prefix(Int(n)) { try add(token) }
        var last = n - 1
        var text = "", reason = "length"
        var pending = Data()
        var generated = 0
        var first: Double?
        var piece = [CChar](repeating: 0, count: 4096)
        for _ in 0..<input.count {
            try Task.checkCancellation()
            guard ProcessInfo.processInfo.systemUptime - start < 90,
                  ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else { throw Issue.limit }
            guard llama_batch_ext_set_output_logits(batch, last, true),
                  llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) == 0 else { throw Issue.failed }
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) { reason = "stop"; break }
            guard token >= 0 else { throw Issue.failed }
            if first == nil { first = (ProcessInfo.processInfo.systemUptime - start) * 1000 }
            generated += 1
            let length = llama_token_to_piece(vocab, token, &piece, Int32(piece.count), 0, false)
            guard length >= 0, text.utf8.count + pending.count + Int(length) <= 65536 else { throw Issue.limit }
            pending.append(contentsOf: piece.prefix(Int(length)).map { UInt8(bitPattern: $0) })
            if let delta = String(data: pending, encoding: .utf8), !delta.isEmpty {
                text += delta
                try emit(delta)
                pending.removeAll(keepingCapacity: true)
            }
            llama_batch_ext_clear(batch)
            try add(token)
            last = 0
        }
        if !pending.isEmpty {
            let delta = String(decoding: pending, as: UTF8.self)
            try emit(delta)
            text += delta
        }
        try Task.checkCancellation()
        return Result(text: text, promptCount: Int(n), generated: generated, reason: reason,
                      firstMs: first, duration: ProcessInfo.processInfo.systemUptime - start)
    }
    #else
    private init() { summary = "" }
    #endif
}
