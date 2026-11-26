import Foundation
import Network

/// Integration point for the upcoming secure tunnel system.
///
/// On iOS 17+ the browser applies whatever `ProxyConfiguration`s the active
/// tunnel supplies to its `WKWebsiteDataStore`, so every request the web
/// view makes (including subresources and websockets) is relayed through
/// the tunnel — no packet-tunnel entitlement required for the in-app
/// browsing case. A full-device option can later be added with a
/// Network Extension (`NEPacketTunnelProvider`) in a separate target.
protocol SecureTunnelProvider {
    /// Human-readable name for diagnostics UI.
    var displayName: String { get }

    /// True when policy requires the tunnel to be up before browsing
    /// private resources.
    var isRequired: Bool { get }

    /// Proxy configurations to install on the web view's data store.
    /// Return an empty array for direct connections.
    func proxyConfigurations() -> [ProxyConfiguration]
}

/// Default provider used until the tunnel system ships: direct connections.
struct DirectConnectionProvider: SecureTunnelProvider {
    let displayName = "Direct (no tunnel)"
    let isRequired = false

    func proxyConfigurations() -> [ProxyConfiguration] { [] }
}

/// Example of what the real tunnel integration will look like — an
/// HTTP CONNECT or SOCKSv5 relay terminated inside the corporate network,
/// typically authenticated with mutual TLS or a per-session token.
///
///     struct CorporateTunnelProvider: SecureTunnelProvider {
///         let endpoint: NWEndpoint
///         var displayName: String { "Corporate relay" }
///         var isRequired: Bool { true }
///
///         func proxyConfigurations() -> [ProxyConfiguration] {
///             let proxy = ProxyConfiguration(httpCONNECTProxy: endpoint, tlsOptions: .init())
///             return [proxy]
///         }
///     }
