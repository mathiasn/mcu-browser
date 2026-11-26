import SwiftUI
import WebKit

/// Bridges the hardened WKWebView into SwiftUI, mounted inside the
/// screenshot-proof secure canvas.
struct SecureWebViewRepresentable: UIViewRepresentable {
    @ObservedObject var model: BrowserViewModel
    let policy: BrowserPolicy
    let tunnel: SecureTunnelProvider

    func makeCoordinator() -> WebViewCoordinator {
        WebViewCoordinator(model: model, policy: policy)
    }

    func makeUIView(context: Context) -> SecureCanvasHostView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = policy.ephemeralSession ? .nonPersistent() : .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsAirPlayForMediaPlayback = false
        configuration.allowsPictureInPictureMediaPlayback = false
        configuration.dataDetectorTypes = [] // no auto tel:/address links out of the app

        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = preferences

        for script in LeakPreventionScripts.userScripts(for: policy) {
            configuration.userContentController.addUserScript(script)
        }

        // Secure tunnel hook: when a tunnel is active, all web traffic is
        // relayed through it (iOS 17+). Until then this is a no-op.
        if #available(iOS 17.0, *) {
            configuration.websiteDataStore.proxyConfigurations = tunnel.proxyConfigurations()
        }

        let webView = SecureWKWebView(frame: .zero, configuration: configuration)
        webView.policy = policy
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsLinkPreview = false       // no peek/pop sheet with share actions
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        #endif

        context.coordinator.attach(webView: webView)

        let host = SecureCanvasHostView()
        if policy.blockScreenCapture {
            host.embed(webView)
            DispatchQueue.main.async {
                model.screenshotShieldUnavailable = !host.isProtectionActive
            }
        } else {
            host.addSubview(webView)
            webView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                webView.leadingAnchor.constraint(equalTo: host.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: host.trailingAnchor),
                webView.topAnchor.constraint(equalTo: host.topAnchor),
                webView.bottomAnchor.constraint(equalTo: host.bottomAnchor),
            ])
        }

        webView.load(URLRequest(url: policy.homeURL))
        return host
    }

    func updateUIView(_ uiView: SecureCanvasHostView, context: Context) {
        context.coordinator.policy = policy
        context.coordinator.webView?.policy = policy

        if let command = model.pendingCommand {
            DispatchQueue.main.async { model.pendingCommand = nil }
            guard let webView = context.coordinator.webView else { return }
            switch command {
            case .load(let url): webView.load(URLRequest(url: url))
            case .reload: webView.reload()
            case .stop: webView.stopLoading()
            case .goBack: webView.goBack()
            case .goForward: webView.goForward()
            }
        }
    }
}
