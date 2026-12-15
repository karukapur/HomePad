#if os(macOS)
import XCTest
import WebKit

final class WebKitTests: XCTestCase {
    @MainActor func testDashboardInWebKit() async throws {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.addUserScript(WKUserScript(source: """
            window.fetch = async () => { throw Error('Offline fixture'); };
            window.scriptErrors = 0;
            window.addEventListener('error', () => window.scriptErrors++);
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let page = WKWebView(frame: CGRect(x: 0, y: 0, width: 820, height: 1024), configuration: config)
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("HomePad/Core/Dashboard/dashboard.html")
        page.loadHTMLString(try String(contentsOf: url, encoding: .utf8),
                            baseURL: URL(string: "https://127.0.0.1:8800/"))
        for _ in 0..<100 {
            try await Task.sleep(for: .milliseconds(50))
            if !page.isLoading { break }
        }
        XCTAssertFalse(page.isLoading)
        let result = try await page.evaluateJavaScript("""
            (() => {
                const paths = Array.from(document.querySelectorAll('symbol path'));
                if (paths.length !== 74 || paths.some(p => !(p.getTotalLength() > 0))) return 'symbols';
                for (const name of ['catalogue','files','scripts','logs','private','overview']) {
                    location.hash = name;
                    navigate();
                    if (document.querySelector('[data-view="' + name + '"]').hidden) return name;
                }
                if (document.querySelector('#language').value !== 'command') return 'commands';
                return scriptErrors === 0 ? 'ok' : 'script error';
            })()
            """)
        XCTAssertEqual(result as? String, "ok")
    }
}
#endif
