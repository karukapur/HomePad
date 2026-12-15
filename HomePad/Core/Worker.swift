import Foundation
import CryptoKit
import Security

/// The coordinator can only contact the literal endpoint approved on the device.
struct Worker {
    let endpoint: Listener
    let fingerprint: String
    let password: String

    init(endpoint: Listener, fingerprint: String, password: String) throws {
        let hash = fingerprint.lowercased()
        guard endpoint.secure, hash.utf8.count == 64, hash.allSatisfy(\.isHexDigit),
              Data(base64Encoded: password)?.count == 12 else { throw URLError(.badURL) }
        self.endpoint = endpoint
        self.fingerprint = hash
        self.password = password
    }

    // Check suitability locally. Each client must independently establish trust.
    static func validate(_ identity: SecIdentity, for ip: String) throws {
        var certificate: SecCertificate?
        var trust: SecTrust?
        guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess, let certificate,
              SecTrustCreateWithCertificates(certificate, SecPolicyCreateSSL(true, ip as CFString), &trust) == errSecSuccess,
              let trust, SecTrustSetNetworkFetchAllowed(trust, false) == errSecSuccess,
              SecTrustSetAnchorCertificates(trust, [certificate] as CFArray) == errSecSuccess,
              SecTrustEvaluateWithError(trust, nil) else { throw URLError(.serverCertificateUntrusted) }
    }

    static func fingerprint(_ identity: SecIdentity) throws -> String {
        var cert: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &cert) == errSecSuccess, let cert else { throw URLError(.badServerResponse) }
        return fingerprint(cert)
    }

    static func fingerprint(_ cert: SecCertificate) -> String {
        SHA256.hash(data: SecCertificateCopyData(cert) as Data).map { String(format: "%02x", $0) }.joined()
    }

    func send(_ body: Data) async throws -> Data {
        guard body.count <= 16384, let url = URL(string: endpoint.url + "/api/v1/worker") else { throw URLError(.badURL) }
        let config = URLSessionConfiguration.ephemeral
        config.urlCredentialStorage = nil
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 12
        let verifier = WorkerTrust(hash: fingerprint)
        let session = URLSession(configuration: config, delegate: verifier, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("Basic " + Data("worker:\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        request.setValue(endpoint.url, forHTTPHeaderField: "Origin")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (stream, response) = try await session.bytes(for: request, delegate: verifier)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in stream {
            guard data.count < 65536 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        guard try JSONSerialization.jsonObject(with: data) is [String: Any] else { throw URLError(.cannotParseResponse) }
        return data
    }
}

private final class WorkerTrust: NSObject, URLSessionTaskDelegate {
    let pin: String
    init(hash: String) { self.pin = hash }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        var trustError: CFError?
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust,
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first,
              Worker.fingerprint(leaf) == pin,
              SecTrustSetNetworkFetchAllowed(trust, false) == errSecSuccess,
              SecTrustSetAnchorCertificates(trust, [leaf] as CFArray) == errSecSuccess,
              SecTrustEvaluateWithError(trust, &trustError) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}
