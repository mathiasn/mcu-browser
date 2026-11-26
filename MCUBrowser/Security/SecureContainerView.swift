import SwiftUI
import UIKit

/// Hosts arbitrary UIKit content inside the private canvas view of a secure
/// `UITextField`. Content rendered inside that canvas is excluded from
/// screenshots, screen recordings, AirPlay mirroring, and QuickTime capture
/// by the system compositor — the captured frame shows it blank.
///
/// This is the same technique used by banking and DRM apps. It relies on the
/// internal view hierarchy of `UITextField` (a `_UITextLayoutCanvasView`
/// subview on iOS 15+). The lookup is done defensively: if the canvas cannot
/// be found on a future OS release, the content is hosted normally and
/// `isProtectionActive` reports `false` so the app can fall back to
/// detection-based mitigations (see `CaptureMonitor`).
final class SecureCanvasHostView: UIView {
    private let secureField = UITextField()
    private(set) var isProtectionActive = false
    /// The view content should be added to.
    private(set) var contentHost: UIView = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setUp()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    private func setUp() {
        secureField.isSecureTextEntry = true
        secureField.isUserInteractionEnabled = false
        secureField.backgroundColor = .clear
        // The canvas subview is created lazily; force it into existence.
        secureField.setNeedsLayout()
        secureField.layoutIfNeeded()

        if let canvas = Self.findCanvas(in: secureField) {
            // Mount the text field invisibly, then pin our content inside
            // the secure canvas so the compositor treats it as secure text.
            addSubview(secureField)
            secureField.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                secureField.leadingAnchor.constraint(equalTo: leadingAnchor),
                secureField.trailingAnchor.constraint(equalTo: trailingAnchor),
                secureField.topAnchor.constraint(equalTo: topAnchor),
                secureField.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            canvas.isUserInteractionEnabled = true
            contentHost = canvas
            isProtectionActive = true
        } else {
            // Fallback: host directly; capture detection still applies.
            contentHost = self
            isProtectionActive = false
        }
    }

    /// Embeds `view` filling the protected region.
    func embed(_ view: UIView) {
        contentHost.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: contentHost.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: contentHost.trailingAnchor),
            view.topAnchor.constraint(equalTo: contentHost.topAnchor),
            view.bottomAnchor.constraint(equalTo: contentHost.bottomAnchor),
        ])
    }

    private static func findCanvas(in field: UITextField) -> UIView? {
        // iOS 15+: _UITextLayoutCanvasView carries the secure flag.
        field.subviews.first { String(describing: type(of: $0)).contains("CanvasView") }
    }
}
