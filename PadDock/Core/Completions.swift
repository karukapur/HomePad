import Foundation
import FlyingFox
import FlyingSocks

struct CompletionEnvelope: Sendable {
    let id = "cmpl-" + UUID().uuidString
    let created = Int(Date().timeIntervalSince1970)
    func json(text: String, result: GGUF.Result? = nil) throws -> Data {
        let choice: [String: Any] = ["text": text, "index": 0, "logprobs": NSNull(),
                                     "finish_reason": result?.reason as Any? ?? NSNull()]
        var body: [String: Any] = ["id": id, "object": "text_completion", "created": created,
                                   "model": "local-gguf", "choices": [choice]]
        if let result {
            body["usage"] = ["prompt_tokens": result.promptCount, "completion_tokens": result.generated,
                             "total_tokens": result.generated + result.promptCount]
        }
        return try JSONSerialization.data(withJSONObject: body)
    }
    func event(_ delta: String, final: GGUF.Result? = nil) throws -> Data {
        Data("data: ".utf8) + (try json(text: delta, result: final)) + Data("\n\n".utf8)
    }
}

struct CompletionStream: AsyncBufferedSequence {
    typealias Element = UInt8
    let source: AsyncStream<Data>
    func makeAsyncIterator() -> Iterator { Iterator(bytes: source.makeAsyncIterator()) }
    struct Iterator: AsyncBufferedIteratorProtocol {
        var bytes: AsyncStream<Data>.Iterator
        var buffer = Data()
        mutating func next() async throws -> UInt8? { try await nextBuffer(suggested: 1)?.first }
        mutating func nextBuffer(suggested count: Int) async throws -> Data? {
            if buffer.isEmpty {
                guard let next = await bytes.next() else { return nil }
                buffer = next
            }
            let size = Swift.min(buffer.count, count)
            defer { buffer.removeFirst(size) }
            return buffer.prefix(size)
        }
    }
}
