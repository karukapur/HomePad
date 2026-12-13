import WebKit

@MainActor final class PythonRun: NSObject, WKNavigationDelegate {
    private var view: WKWebView?
    private var watchdog: Task<Void, Never>?
    private var completion: ((String, String) -> Void)?
    private var arguments = [String: String]()

    func start(_ source: String, snapshot: String, completion: @escaping (String, String) -> Void) {
        self.completion = completion
        arguments = ["source": source, "snapshot": snapshot]
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let page = WKWebView(frame: .zero, configuration: config)
        view = page
        page.navigationDelegate = self
        page.loadHTMLString("""
        <!doctype html><meta http-equiv="Content-Security-Policy"
        content="default-src 'none'; script-src 'wasm-unsafe-eval' blob:; worker-src blob:; connect-src blob:">
        """, baseURL: nil)
        watchdog = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            self?.finish("Timed out", "The interpreter did not respond.")
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        func asset(_ name: String) throws -> Data {
            guard let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Runtime")
            else { throw CocoaError(.fileNoSuchFile) }
            return try Data(contentsOf: url)
        }
        do {
            arguments["binary"] = try asset("micropython.wasm").base64EncodedString()
            arguments["moduleText"] = String(decoding: try asset("micropython.mjs"), as: UTF8.self)
            let runner = String(decoding: try asset("runner.js"), as: UTF8.self)
            webView.callAsyncJavaScript(runner, arguments: arguments, in: nil, in: .page) { [weak self] result in
                guard let data = (try? result.get()) as? [String: String],
                      let state = data["state"], let output = data["output"] else {
                    self?.finish("Failed", "WebKit could not start MicroPython.")
                    return
                }
                self?.finish(state, output)
            }
        } catch { finish("Failed", "Missing runtime resources.") }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        finish("Failed", "WebKit stopped the interpreter.")
    }

    func stop() { finish("Stopped", "") }

    private func finish(_ state: String, _ output: String) {
        watchdog?.cancel()
        view?.navigationDelegate = nil
        view?.loadHTMLString("", baseURL: nil)
        view = nil
        let callback = completion
        completion = nil
        callback?(state, output)
    }
}
