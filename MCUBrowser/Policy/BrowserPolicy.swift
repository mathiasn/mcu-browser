import Foundation

/// The data-loss-prevention policy the browser enforces.
///
/// Defaults are the most restrictive settings; MDM Managed App Configuration
/// can relax individual controls per deployment (see `ManagedConfigurationReader`).
struct BrowserPolicy: Equatable {
    /// Page loaded at launch and when the user taps Home.
    var homeURL: URL = URL(string: "https://intranet.example.com")!

    /// Hosts the browser may navigate to. Empty means any host is allowed.
    /// Entries match the host exactly or as a parent domain
    /// (`example.com` also allows `portal.example.com`).
    var allowedHosts: [String] = []

    /// Block every file download (attachments, non-renderable MIME types,
    /// blob:/data: navigations, anchor `download` attributes).
    var blockDownloads: Bool = true

    /// Blank the app's content in screenshots and screen recordings,
    /// and cover it while recording/mirroring is active.
    var blockScreenCapture: Bool = true

    /// Disable copy/cut/share/lookup of page content.
    var blockCopy: Bool = true

    /// Disable window.print and the system share sheet from pages.
    var blockPrinting: Bool = true

    /// Never allow navigation to hand off to another app
    /// (tel:, mailto:, facetime:, itms:, custom schemes, universal links).
    var blockExternalApps: Bool = true

    /// Use a non-persistent website data store: no cookies, cache, or
    /// history survive the process.
    var ephemeralSession: Bool = true

    /// Refuse to run on jailbroken/compromised devices.
    var blockOnCompromisedDevice: Bool = true

    /// Clear anything this app put on the pasteboard when backgrounded.
    var clearPasteboardOnBackground: Bool = true

    /// Cover content with a privacy shield in the app switcher.
    var obscureInAppSwitcher: Bool = true

    /// Returns true when `url` passes the scheme and allowlist rules.
    func allowsNavigation(to url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        guard ["https", "http", "about"].contains(scheme) else { return false }
        if scheme == "about" { return true }
        guard !allowedHosts.isEmpty else { return true }
        guard let host = url.host?.lowercased() else { return false }
        return allowedHosts.contains { entry in
            let entry = entry.lowercased()
            return host == entry || host.hasSuffix("." + entry)
        }
    }
}

/// A navigation or action the policy engine refused, surfaced to the user.
struct BlockedEvent: Identifiable, Equatable {
    enum Kind: String {
        case download = "Download blocked"
        case navigation = "Navigation blocked"
        case externalApp = "External app blocked"
        case capture = "Screen capture detected"
    }

    let id = UUID()
    let kind: Kind
    let detail: String
    let date = Date()
}
