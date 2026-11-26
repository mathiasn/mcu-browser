import Foundation
import Combine

/// Reads policy overrides pushed by an MDM through Managed App Configuration
/// (the `com.apple.configuration.managed` dictionary in UserDefaults).
///
/// Supported keys (all optional; omitted keys keep the restrictive default):
/// - `homeURL` (string)
/// - `allowedHosts` (array of strings)
/// - `blockDownloads`, `blockScreenCapture`, `blockCopy`, `blockPrinting`,
///   `blockExternalApps`, `ephemeralSession`, `blockOnCompromisedDevice`,
///   `clearPasteboardOnBackground`, `obscureInAppSwitcher` (booleans)
enum ManagedConfigurationReader {
    static let managedConfigKey = "com.apple.configuration.managed"

    static func currentPolicy() -> BrowserPolicy {
        var policy = BrowserPolicy()
        guard let config = UserDefaults.standard.dictionary(forKey: managedConfigKey) else {
            return policy
        }

        if let urlString = config["homeURL"] as? String, let url = URL(string: urlString),
           ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
            policy.homeURL = url
        }
        if let hosts = config["allowedHosts"] as? [String] {
            policy.allowedHosts = hosts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }

        func flag(_ key: String, _ keyPath: WritableKeyPath<BrowserPolicy, Bool>) {
            if let value = config[key] as? Bool {
                policy[keyPath: keyPath] = value
            }
        }
        flag("blockDownloads", \.blockDownloads)
        flag("blockScreenCapture", \.blockScreenCapture)
        flag("blockCopy", \.blockCopy)
        flag("blockPrinting", \.blockPrinting)
        flag("blockExternalApps", \.blockExternalApps)
        flag("ephemeralSession", \.ephemeralSession)
        flag("blockOnCompromisedDevice", \.blockOnCompromisedDevice)
        flag("clearPasteboardOnBackground", \.clearPasteboardOnBackground)
        flag("obscureInAppSwitcher", \.obscureInAppSwitcher)

        return policy
    }
}

/// Observable wrapper so views react when the MDM pushes new configuration.
final class PolicyStore: ObservableObject {
    @Published private(set) var policy: BrowserPolicy

    private var cancellable: AnyCancellable?

    init() {
        policy = ManagedConfigurationReader.currentPolicy()
        cancellable = NotificationCenter.default
            .publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reloadFromManagedConfiguration() }
    }

    func reloadFromManagedConfiguration() {
        let fresh = ManagedConfigurationReader.currentPolicy()
        if fresh != policy {
            policy = fresh
        }
    }
}
