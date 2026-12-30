import UIKit
import WebKit

@MainActor
final class WebMicrophone: NSObject {
    struct Interrupted: Error {
        let reason: String
    }

    private struct Capture {
        let id: Int
        let continuation: AsyncThrowingStream<Data, any Error>.Continuation
    }

    private static let origin = URL(string: "https://sori.invalid/")!
    private static let page = Bundle.main.url(forResource: "microphone", withExtension: "html")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    private weak var container: UIView?
    private var webView: WKWebView?
    private var isReady = false
    private var lastID = 0
    private var capture: Capture?
    private var heartbeat: Task<Void, Never>?

    func attach(to view: UIView) {
        container = view
        guard webView == nil else { return }
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.add(WeakMessageHandler(self), name: "microphone")
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: configuration)
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.alpha = 0.01
        webView.isUserInteractionEnabled = false
        webView.accessibilityElementsHidden = true
        view.insertSubview(webView, at: 0)
        self.webView = webView
        webView.loadHTMLString(Self.page, baseURL: Self.origin)
    }

    func detach() {
        finish(throwing: nil)
        webView?.stopLoading()
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "microphone")
        webView?.removeFromSuperview()
        webView = nil
        isReady = false
    }

    func start() -> AsyncThrowingStream<Data, any Error> {
        finish(throwing: nil)
        lastID += 1
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: Data.self)
        capture = Capture(id: lastID, continuation: continuation)
        if isReady {
            beginCapture()
        } else if let container {
            attach(to: container)
        }
        return stream
    }

    func stop() {
        guard let id = capture?.id else { return }
        guard isReady else { return finish(throwing: nil) }
        run("end(\(id))")
        Task {
            try? await Task.sleep(for: .seconds(1))
            if capture?.id == id { finish(throwing: nil) }
        }
    }

    private func beginCapture() {
        guard let id = capture?.id else { return }
        run("begin(\(id))")
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                self?.run("heartbeat()")
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func run(_ script: String) {
        webView?.evaluateJavaScript(script + "; 0") { [weak self] _, error in
            if let error { self?.finish(throwing: Interrupted(reason: error.localizedDescription)) }
        }
    }

    private func finish(throwing error: (any Error)?) {
        heartbeat?.cancel()
        heartbeat = nil
        capture?.continuation.finish(throwing: error)
        capture = nil
    }

    fileprivate func receive(_ body: Any) {
        guard let message = body as? [String: Any], let type = message["type"] as? String else { return }
        if type == "ready" {
            isReady = true
            Trace.mark("page ready")
            beginCapture()
            return
        }
        guard let capture, message["id"] as? Int == capture.id else { return }
        switch type {
        case "audio":
            guard let text = message["data"] as? String, let data = Data(base64Encoded: text) else { return }
            capture.continuation.yield(data)
        case "stopped":
            finish(throwing: nil)
        case "failed":
            finish(throwing: Interrupted(reason: message["reason"] as? String ?? ""))
        default:
            break
        }
    }
}

extension WebMicrophone: WKUIDelegate, WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void
    ) {
        decisionHandler(type == .microphone ? .grant : .deny)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Trace.mark("web process terminated")
        finish(throwing: Interrupted(reason: "web-process-terminated"))
        detach()
    }
}

private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WebMicrophone?

    init(_ target: WebMicrophone) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.receive(message.body)
    }
}
