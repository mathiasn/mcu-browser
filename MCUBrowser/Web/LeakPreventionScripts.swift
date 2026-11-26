import WebKit

/// JavaScript injected into every frame at document start to close
/// page-level exfiltration paths. Defense in depth: the native layer
/// also blocks downloads, printing, and sharing.
enum LeakPreventionScripts {
    static func userScripts(for policy: BrowserPolicy) -> [WKUserScript] {
        var sources: [String] = []

        if policy.blockPrinting {
            sources.append(blockPrintAndShare)
        }
        if policy.blockDownloads {
            sources.append(blockDownloadVectors)
        }
        if policy.blockCopy {
            sources.append(blockSelectionAndClipboard)
        }

        return sources.map {
            WKUserScript(source: $0, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        }
    }

    private static let blockPrintAndShare = """
    (function () {
        'use strict';
        try { window.print = function () {}; } catch (e) {}
        try {
            if (navigator.share) {
                navigator.share = function () {
                    return Promise.reject(new DOMException('Sharing is disabled by policy', 'NotAllowedError'));
                };
            }
            if (navigator.canShare) { navigator.canShare = function () { return false; }; }
        } catch (e) {}
        window.addEventListener('beforeprint', function (e) { e.preventDefault(); }, true);
    })();
    """

    private static let blockDownloadVectors = """
    (function () {
        'use strict';
        // Neutralize <a download> and clicks that would trigger a download.
        document.addEventListener('click', function (event) {
            var anchor = event.target && event.target.closest ? event.target.closest('a[download]') : null;
            if (anchor) {
                event.preventDefault();
                event.stopPropagation();
            }
        }, true);
        var observer = new MutationObserver(function (mutations) {
            mutations.forEach(function (m) {
                var nodes = [];
                if (m.type === 'attributes' && m.target.nodeType === 1) { nodes = [m.target]; }
                m.addedNodes && m.addedNodes.forEach(function (n) {
                    if (n.nodeType === 1) {
                        nodes.push(n);
                        if (n.querySelectorAll) {
                            n.querySelectorAll('a[download]').forEach(function (a) { nodes.push(a); });
                        }
                    }
                });
                nodes.forEach(function (n) {
                    if (n.removeAttribute && n.hasAttribute && n.hasAttribute('download')) {
                        n.removeAttribute('download');
                    }
                });
            });
        });
        var start = function () {
            observer.observe(document.documentElement, {
                subtree: true, childList: true, attributes: true, attributeFilter: ['download']
            });
        };
        if (document.documentElement) { start(); }
        else { document.addEventListener('DOMContentLoaded', start); }
    })();
    """

    private static let blockSelectionAndClipboard = """
    (function () {
        'use strict';
        var style = document.createElement('style');
        style.textContent = 'body, body * { -webkit-user-select: none !important; -webkit-touch-callout: none !important; }' +
            'input, textarea, [contenteditable] { -webkit-user-select: auto !important; }';
        var attach = function () { (document.head || document.documentElement).appendChild(style); };
        if (document.documentElement) { attach(); }
        else { document.addEventListener('DOMContentLoaded', attach); }
        ['copy', 'cut'].forEach(function (type) {
            document.addEventListener(type, function (e) {
                var t = e.target;
                var editable = t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.isContentEditable);
                if (!editable) {
                    e.preventDefault();
                    if (e.clipboardData) { e.clipboardData.setData('text/plain', ''); }
                }
            }, true);
        });
        if (navigator.clipboard) {
            navigator.clipboard.write = navigator.clipboard.writeText = function () {
                return Promise.reject(new DOMException('Clipboard is disabled by policy', 'NotAllowedError'));
            };
        }
    })();
    """
}
