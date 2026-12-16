import Foundation
import FlyingFox

// Adapted from FlyingFox FileHTTPHandler (MIT, see Dashboard/FlyingFox.txt).
// Keep the granted inode open so a replacement path cannot change the stream.
struct Playback {
    let file: FileHandle
    let size: Int
    let type: String
    let peer: String

    init(store: FileStore, path: String, peer: String) throws {
        let (file, size, name) = try store.read(path)
        let types = ["mp4":"video/mp4", "webm":"video/webm", "mp3":"audio/mpeg",
                     "m4a":"audio/mp4", "wav":"audio/wav", "ogg":"audio/ogg"]
        guard size > 0, let type = types[(name as NSString).pathExtension.lowercased()] else { throw FileIssue.invalid }
        self.file = file
        self.size = size
        self.type = type
        self.peer = peer
    }

    private func bounds(_ value: String) -> Range<Int>? {
        guard value.hasPrefix("bytes="), value.utf8.count <= 64 else { return nil }
        let fields = value.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard fields.count == 2, fields.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        if fields[0].isEmpty {
            guard let suffix = Int(fields[1]), suffix > 0 else { return nil }
            return max(0, size - suffix)..<size
        }
        guard let start = Int(fields[0]), start < size else { return nil }
        if fields[1].isEmpty { return start..<size }
        guard let end = Int(fields[1]), end >= start else { return nil }
        return start..<(min(size - 1, end) + 1)
    }

    func response(_ request: HTTPRequest, headers: HTTPHeaders, share: FileShare, ticket: String) -> HTTPResponse {
        var headers = headers
        headers[.contentType] = type
        headers[.acceptRanges] = "bytes"
        var range = 0..<size
        let partial = request.headers[.range]
        if let partial {
            guard let selection = bounds(partial) else {
                headers[.contentRange] = "bytes */\(size)"
                return HTTPResponse(statusCode: .rangeNotSatisfiable, headers: headers)
            }
            range = selection
            headers[.contentRange] = "bytes \(range.lowerBound)-\(range.upperBound - 1)/\(size)"
        }
        let stream = OpenFileBytes(handle: file, share: share, remaining: range.count, offset: range.lowerBound, playbackTicket: ticket)
        return HTTPResponse(statusCode: partial == nil ? .ok : .partialContent, headers: headers,
                            body: HTTPBodySequence(from: stream, count: range.count, suggestedBufferSize: 65536))
    }
}
