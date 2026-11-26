import Foundation
import Combine
import WebKit

/// Drives the browser UI and relays commands to the web view.
final class BrowserViewModel: ObservableObject {
    @Published var addressText: String = ""
    @Published var currentURL: URL?
    @Published var isLoading: Bool = false
    @Published var estimatedProgress: Double = 0
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var pageTitle: String = ""
    @Published var lastBlockedEvent: BlockedEvent?
    @Published private(set) var blockedEvents: [BlockedEvent] = []
    /// True when the secure-canvas screenshot shield could not be installed
    /// on this OS version, so only detection-based mitigations are active.
    @Published var screenshotShieldUnavailable: Bool = false

    /// One-shot commands consumed by the representable.
    enum Command: Equatable {
        case load(URL)
        case reload
        case stop
        case goBack
        case goForward
    }
    @Published var pendingCommand: Command?

    func recordBlocked(_ kind: BlockedEvent.Kind, detail: String) {
        let event = BlockedEvent(kind: kind, detail: detail)
        blockedEvents.append(event)
        lastBlockedEvent = event
    }

    func submitAddress(policy: BrowserPolicy) {
        guard let url = Self.url(from: addressText) else { return }
        guard policy.allowsNavigation(to: url) else {
            recordBlocked(.navigation, detail: url.absoluteString)
            return
        }
        pendingCommand = .load(url)
    }

    func goHome(policy: BrowserPolicy) {
        pendingCommand = .load(policy.homeURL)
    }

    /// Turns typed text into a URL. HTTPS is assumed when no scheme is given;
    /// there is deliberately no search-engine fallback (keeps queries from
    /// leaking to a third party by default).
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains("://") {
            return URL(string: trimmed)
        }
        guard trimmed.contains("."), !trimmed.contains(" ") else { return nil }
        return URL(string: "https://" + trimmed)
    }
}
