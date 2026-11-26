import UIKit
import Combine

/// Tracks conditions under which the screen contents could leave the device:
/// active screen recording / AirPlay mirroring, screenshots being taken,
/// and the app moving to the background (app-switcher snapshot).
final class CaptureMonitor: ObservableObject {
    /// True while the screen is being recorded, mirrored, or captured.
    @Published private(set) var screenIsCaptured: Bool = UIScreen.main.isCaptured

    /// Set by the app when it resigns active so views can shield content
    /// before the system takes the app-switcher snapshot.
    @Published var appIsObscured: Bool = false

    /// Incremented every time the user takes a screenshot, so the UI can
    /// warn and the event can be audited. (iOS cannot veto a screenshot;
    /// the secure-canvas rendering is what keeps the pixels blank.)
    @Published private(set) var screenshotCount: Int = 0

    private var cancellables: Set<AnyCancellable> = []

    init() {
        NotificationCenter.default
            .publisher(for: UIScreen.capturedDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.screenIsCaptured = UIScreen.main.isCaptured
            }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: UIApplication.userDidTakeScreenshotNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.screenshotCount += 1
            }
            .store(in: &cancellables)
    }
}
