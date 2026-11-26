import SwiftUI

@main
struct MCUBrowserApp: App {
    @StateObject private var policyStore = PolicyStore()
    @StateObject private var captureMonitor = CaptureMonitor()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(policyStore)
                .environmentObject(captureMonitor)
                .onChange(of: scenePhase) { _, newPhase in
                    handleScenePhase(newPhase)
                }
        }
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background, .inactive:
            captureMonitor.appIsObscured = true
            if policyStore.policy.clearPasteboardOnBackground {
                PasteboardGuard.clearIfTainted()
            }
        case .active:
            captureMonitor.appIsObscured = false
            policyStore.reloadFromManagedConfiguration()
        @unknown default:
            break
        }
    }
}

/// Decides whether the browser may run at all (compliance gate), then shows it.
struct RootView: View {
    @EnvironmentObject private var policyStore: PolicyStore
    @State private var complianceFailure: String?

    var body: some View {
        Group {
            if let reason = complianceFailure {
                ComplianceBlockedView(reason: reason)
            } else {
                BrowserView()
            }
        }
        .onAppear(perform: runComplianceChecks)
    }

    private func runComplianceChecks() {
        if policyStore.policy.blockOnCompromisedDevice, DeviceIntegrity.isCompromised {
            complianceFailure = "This device appears to be jailbroken or otherwise compromised. Access to corporate resources is not permitted."
        }
    }
}
