import UIKit

/// Keeps corporate content off the shared system pasteboard.
///
/// Copy is blocked at the web-view layer when policy demands it; this guard
/// is defense in depth for anything that slips through (e.g. form fields).
enum PasteboardGuard {
    private static var appWrotePasteboardChangeCount: Int?

    /// Call whenever this app knowingly writes to the pasteboard so the
    /// guard can tell its own content from the user's unrelated clipboard.
    static func noteAppWrite() {
        appWrotePasteboardChangeCount = UIPasteboard.general.changeCount
    }

    /// Clears the general pasteboard if this app was the last writer.
    /// Never wipes content the user copied in other apps.
    static func clearIfTainted() {
        guard let count = appWrotePasteboardChangeCount,
              UIPasteboard.general.changeCount == count else { return }
        UIPasteboard.general.items = []
        appWrotePasteboardChangeCount = nil
    }

    /// Marks items this app writes as local-only (no Universal Clipboard /
    /// Handoff to other devices) and short-lived.
    static func writeLocalOnly(_ string: String, lifetime: TimeInterval = 60) {
        UIPasteboard.general.setItems(
            [[UIPasteboard.typeAutomatic: string]],
            options: [
                .localOnly: true,
                .expirationDate: Date().addingTimeInterval(lifetime),
            ]
        )
        noteAppWrite()
    }
}
