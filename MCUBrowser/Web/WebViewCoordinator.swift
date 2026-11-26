import WebKit
import Combine

/// Enforces the navigation and download policy. This is the primary
/// data-loss-prevention chokepoint: every navigation, response, popup,
/// and download decision passes through here.
final class WebViewCoordinator: NSObject {
    let model: BrowserViewModel
    var policy: BrowserPolicy
    private(set) weak var webView: SecureWKWebView?
    private var observations: [NSKeyValueObservation] = []

    init(model: BrowserViewModel, policy: BrowserPolicy) {
        self.model = model
        self.policy = policy
    }

    func attach(webView: SecureWKWebView) {
        self.webView = webView
        observations = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.model.estimatedProgress = wv.estimatedProgress }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.model.isLoading = wv.isLoading }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.model.canGoBack = wv.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.model.canGoForward = wv.canGoForward }
            },
            webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.model.currentURL = wv.url
                    if let url = wv.url { self?.model.addressText = url.absoluteString }
                }
            },
            webView.observe(\.title, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.model.pageTitle = wv.title ?? "" }
            },
        ]
    }

    private func blocked(_ kind: BlockedEvent.Kind, _ detail: String) {
        DispatchQueue.main.async { self.model.recordBlocked(kind, detail: detail) }
    }
}

// MARK: - WKNavigationDelegate

extension WebViewCoordinator: WKNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences,
                 decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel, preferences)
            return
        }

        // Anything flagged as a download is refused outright.
        if policy.blockDownloads && navigationAction.shouldPerformDownload {
            blocked(.download, url.absoluteString)
            decisionHandler(.cancel, preferences)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""

        // blob:/data: navigations are a classic in-page download vector.
        if policy.blockDownloads && (scheme == "blob" || scheme == "data") {
            blocked(.download, "\(scheme): navigation")
            decisionHandler(.cancel, preferences)
            return
        }

        // Schemes that would hand content to another app.
        if !["https", "http", "about", "blob", "data"].contains(scheme) {
            if policy.blockExternalApps {
                blocked(.externalApp, url.absoluteString)
                decisionHandler(.cancel, preferences)
            } else {
                decisionHandler(.cancel, preferences) // never leave the app silently either way
            }
            return
        }

        // Host allowlist for main-frame and subframe loads alike.
        if ["https", "http"].contains(scheme), !policy.allowsNavigation(to: url) {
            if navigationAction.targetFrame?.isMainFrame ?? true {
                blocked(.navigation, url.absoluteString)
            }
            decisionHandler(.cancel, preferences)
            return
        }

        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard policy.blockDownloads else {
            decisionHandler(navigationResponse.canShowMIMEType ? .allow : .cancel)
            return
        }

        // Responses the web view cannot render would become downloads.
        if !navigationResponse.canShowMIMEType {
            blocked(.download, navigationResponse.response.url?.absoluteString ?? "unrenderable content")
            decisionHandler(.cancel)
            return
        }

        // Renderable content explicitly served as an attachment.
        if let http = navigationResponse.response as? HTTPURLResponse,
           let disposition = http.value(forHTTPHeaderField: "Content-Disposition")?.lowercased(),
           disposition.contains("attachment") {
            blocked(.download, http.url?.absoluteString ?? "attachment")
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    // If WebKit converts a navigation into a download anyway, cancel it.
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
        blocked(.download, navigationAction.request.url?.absoluteString ?? "download")
        download.cancel(nil)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
        blocked(.download, navigationResponse.response.url?.absoluteString ?? "download")
        download.cancel(nil)
    }
}

// MARK: - WKDownloadDelegate (terminal backstop: no download ever gets a destination)

extension WebViewCoordinator: WKDownloadDelegate {
    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        blocked(.download, suggestedFilename)
        completionHandler(nil) // nil destination cancels the download
    }
}

// MARK: - WKUIDelegate

extension WebViewCoordinator: WKUIDelegate {
    // target=_blank / window.open: load in the same (policed) web view
    // instead of spawning an unmanaged one.
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, policy.allowsNavigation(to: url) {
            webView.load(navigationAction.request)
        } else if let url = navigationAction.request.url {
            blocked(.navigation, url.absoluteString)
        }
        return nil
    }

    // Suppress the long-press context menu (Open in New Tab, Share,
    // Save Image, Copy Link …) entirely.
    func webView(_ webView: WKWebView,
                 contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo,
                 completionHandler: @escaping (UIContextMenuConfiguration?) -> Void) {
        completionHandler(nil)
    }
}
