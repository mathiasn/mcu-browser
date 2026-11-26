# MCU Browser

An enterprise secure browser for iOS built around a single goal: **content viewed in the browser stays in the browser**. It is designed to be deployed through MDM and later paired with a secure tunnel system for reaching private resources.

SwiftUI + WKWebView, no third-party dependencies. Requires Xcode 16+ and iOS 17+.

## Data-loss-prevention controls

| Leak vector | Control |
|---|---|
| File downloads | Four independent layers: navigations flagged `shouldPerformDownload` are cancelled; responses the web view cannot render (or served with `Content-Disposition: attachment`) are cancelled; any `WKDownload` that still materializes is cancelled and never given a destination; injected JS strips `<a download>` attributes and `blob:`/`data:` navigations are refused. |
| Screenshots & screen recording | The web view is mounted inside the secure canvas of a secure `UITextField`, so the compositor blanks it in screenshots, recordings, AirPlay mirroring, and QuickTime capture. Additionally, active recording/mirroring shows a full-screen shield (`UIScreen.isCaptured`), and screenshots are detected and counted for auditing. |
| App-switcher snapshot | A privacy shield covers content the moment the app resigns active, before iOS takes the snapshot. |
| Copy / share / look up | `canPerformAction`/`buildMenu` overrides on the web view remove copy, cut, share, look up, translate, and save-image actions; injected CSS/JS disables selection, touch callouts, `document.execCommand` copy events, and `navigator.clipboard` writes (form fields stay editable). |
| Long-press menus & link previews | The context menu (`Share…`, `Save Image`, `Open in Safari`) is suppressed entirely; `allowsLinkPreview` is off. |
| Printing & web share | Injected JS no-ops `window.print` and rejects `navigator.share`; there is no share or print UI in the app. |
| Hand-off to other apps | Only `https`/`http` navigations are allowed; `tel:`, `mailto:`, `itms:`, custom schemes, and new-window popups never leave the managed web view. AirPlay for media and Picture-in-Picture are disabled, and data detectors are off. |
| Persistence | Ephemeral `WKWebsiteDataStore` by default — no cookies, cache, or history survive the process. Pasteboard content written by the app is local-only, expiring, and cleared on background. |
| Unauthorized destinations | Optional host allowlist enforced on every main-frame and subframe navigation. No search-engine fallback in the address bar, so stray queries don't leak to a third party. |
| Compromised devices | Best-effort jailbreak detection gates the app at launch (pair with MDM attestation server-side). |

All controls default to **on** and can be tuned per-deployment via MDM **Managed App Configuration** — no rebuild needed. See [`docs/ManagedAppConfig.example.plist`](docs/ManagedAppConfig.example.plist) for the supported keys (`homeURL`, `allowedHosts`, and a boolean per control).

## Project layout

```
MCUBrowser/
├── App/            MCUBrowserApp.swift — app entry, scene-phase handling, compliance gate
├── Policy/         BrowserPolicy (the DLP policy) + Managed App Configuration reader
├── Security/       Secure-canvas screenshot shield, capture monitor, jailbreak
│                   detection, pasteboard guard
├── Web/            Hardened WKWebView subclass, navigation/download policy
│                   coordinator, injected leak-prevention scripts, view model
├── UI/             Browser chrome, address bar, shield overlays
└── Tunnel/         SecureTunnelProvider — integration point for the secure tunnel
```

The Xcode project uses folder-synchronized groups, so files added under `MCUBrowser/` are picked up automatically.

## Building

1. Open `MCUBrowser.xcodeproj` in Xcode 16 or later.
2. Set your team and change `PRODUCT_BUNDLE_IDENTIFIER` (currently `com.example.mcubrowser`).
3. Build and run on iOS 17+.

For enterprise distribution, deploy through your MDM (Jamf, Intune, Workspace ONE, Kandji, …) with an App Configuration payload based on the example plist. Recommended companion MDM restrictions: disable iCloud backup for the app, block Open-In to unmanaged apps, and require a device passcode.

## Secure tunnel integration (planned)

`Tunnel/SecureTunnelProvider.swift` defines the seam. The browser already applies the provider's `ProxyConfiguration`s to its `WKWebsiteDataStore` (iOS 17+), which relays **all** web-view traffic — pages, subresources, websockets — through the tunnel without a packet-tunnel VPN entitlement. To integrate:

1. Implement `SecureTunnelProvider` with your relay endpoint (HTTP CONNECT or SOCKSv5, authenticated with mTLS or a per-session token).
2. Inject it in `BrowserView` in place of `DirectConnectionProvider`.
3. If `isRequired` is true, gate browsing on tunnel health.

A full-device option can later be added as a Network Extension (`NEPacketTunnelProvider`) target without touching the DLP layer.

## Honest limitations

No iOS app can make leakage impossible; this app closes the practical avenues and makes the rest detectable:

- **Screenshot blanking relies on a private view hierarchy.** The secure-`UITextField` canvas technique is widely used (banking/DRM apps) but not a documented API. The lookup is defensive: if a future iOS release changes the hierarchy, the app falls back to detection-only mode and flags it via `BrowserViewModel.screenshotShieldUnavailable`. Test on each new iOS version.
- **A camera pointed at the screen** defeats any software control.
- **Jailbreak detection is advisory.** A sufficiently compromised OS can lie to every check; pair with server-side attestation (App Attest) behind the tunnel.
- **Text can be retyped by hand.** DLP reduces friction-free exfiltration; it cannot prevent a determined, authorized viewer from memorizing content.
