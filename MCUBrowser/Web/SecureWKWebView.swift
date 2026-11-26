import WebKit
import UIKit

/// A WKWebView that suppresses the edit actions through which page content
/// can leave the app: copy, cut, share, look up, translate, save image, etc.
final class SecureWKWebView: WKWebView {
    var policy: BrowserPolicy = BrowserPolicy()

    private static let blockedSelectors: [String] = [
        "copy:", "cut:",
        "_share:", "share:",
        "_define:", "_lookup:", "lookup:",
        "_translate:", "translate:",
        "_saveImage:", "saveImage:",
        "_copyImage:", "copyImage:",
        "_addShortcut:", "_promptForReplace:",
        "_findSelected:", "captureTextFromCamera:",
        "_openInNewCanvas:",
    ]

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if policy.blockCopy, Self.blockedSelectors.contains(NSStringFromSelector(action)) {
            return false
        }
        return super.canPerformAction(action, withSender: sender)
    }

    override func buildMenu(with builder: UIMenuBuilder) {
        if policy.blockCopy {
            builder.remove(menu: .share)
            builder.remove(menu: .lookup)
            builder.remove(menu: .learn)
            builder.remove(menu: .standardEdit) // copy / cut / paste group
            if #available(iOS 16.0, *) {
                builder.remove(menu: .find)
            }
        }
        super.buildMenu(with: builder)
    }
}
