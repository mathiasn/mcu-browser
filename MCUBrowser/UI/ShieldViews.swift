import SwiftUI

/// Full-screen cover shown while screen recording / mirroring is active.
struct CaptureShieldView: View {
    var body: some View {
        shieldBackground {
            VStack(spacing: 16) {
                Image(systemName: "video.slash.fill")
                    .font(.system(size: 44))
                Text("Screen Capture Detected")
                    .font(.title2.bold())
                Text("Content is hidden while the screen is being recorded or mirrored.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Cover applied before the app-switcher snapshot is taken.
struct PrivacyShieldView: View {
    var body: some View {
        shieldBackground {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
        }
    }
}

/// Shown instead of the browser when the device fails compliance checks.
struct ComplianceBlockedView: View {
    let reason: String

    var body: some View {
        shieldBackground {
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.red)
                Text("Access Blocked")
                    .font(.title2.bold())
                Text(reason)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Text("Contact your IT administrator for assistance.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Transient banner for blocked downloads / navigations.
struct BlockedBannerView: View {
    let event: BlockedEvent
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text(event.kind.rawValue)
                    .font(.subheadline.bold())
                Text(event.detail)
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.caption.bold())
            }
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.orange.opacity(0.6)))
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .transition(.move(edge: .top).combined(with: .opacity))
        .task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            dismiss()
        }
    }
}

private func shieldBackground<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    ZStack {
        Color(.systemBackground).ignoresSafeArea()
        content().padding(32)
    }
}
