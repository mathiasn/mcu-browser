import SwiftUI

struct BrowserView: View {
    @EnvironmentObject private var policyStore: PolicyStore
    @EnvironmentObject private var captureMonitor: CaptureMonitor
    @StateObject private var model = BrowserViewModel()
    @State private var tunnel: SecureTunnelProvider = DirectConnectionProvider()

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                AddressBar(model: model, policy: policyStore.policy)

                if model.isLoading {
                    ProgressView(value: model.estimatedProgress)
                        .progressViewStyle(.linear)
                        .tint(.accentColor)
                }

                SecureWebViewRepresentable(model: model, policy: policyStore.policy, tunnel: tunnel)
                    .ignoresSafeArea(.container, edges: .bottom)

                NavigationToolbar(model: model, policy: policyStore.policy)
            }

            // Shields are drawn above everything, including the toolbar.
            if policyStore.policy.blockScreenCapture && captureMonitor.screenIsCaptured {
                CaptureShieldView()
            }
            if policyStore.policy.obscureInAppSwitcher && captureMonitor.appIsObscured {
                PrivacyShieldView()
            }
        }
        .overlay(alignment: .top) {
            if let event = model.lastBlockedEvent {
                BlockedBannerView(event: event) {
                    model.lastBlockedEvent = nil
                }
            }
        }
        .animation(.easeInOut(duration: 0.15), value: captureMonitor.appIsObscured)
        .animation(.easeInOut(duration: 0.15), value: captureMonitor.screenIsCaptured)
    }
}

private struct NavigationToolbar: View {
    @ObservedObject var model: BrowserViewModel
    let policy: BrowserPolicy

    var body: some View {
        HStack(spacing: 0) {
            toolbarButton("chevron.backward", enabled: model.canGoBack) { model.pendingCommand = .goBack }
            toolbarButton("chevron.forward", enabled: model.canGoForward) { model.pendingCommand = .goForward }
            Spacer()
            toolbarButton("house", enabled: true) { model.goHome(policy: policy) }
            Spacer()
            // Deliberately no share, print, or download buttons.
            if model.isLoading {
                toolbarButton("xmark", enabled: true) { model.pendingCommand = .stop }
            } else {
                toolbarButton("arrow.clockwise", enabled: true) { model.pendingCommand = .reload }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private func toolbarButton(_ systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 44, height: 44)
        }
        .disabled(!enabled)
    }
}
