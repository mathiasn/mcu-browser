import UIKit

/// Best-effort jailbreak / compromise detection.
///
/// No client-side check is conclusive on a compromised device; treat this as
/// one signal. Pair it with MDM compliance attestation and, when available,
/// App Attest / DeviceCheck on the server side of the secure tunnel.
enum DeviceIntegrity {
    static var isCompromised: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return hasSuspiciousFiles || canWriteOutsideSandbox || canOpenSuspiciousSchemes
        #endif
    }

    private static var hasSuspiciousFiles: Bool {
        let paths = [
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/usr/sbin/sshd",
            "/bin/bash",
            "/etc/apt",
            "/private/var/lib/apt",
            "/var/jb",
        ]
        return paths.contains { FileManager.default.fileExists(atPath: $0) }
    }

    private static var canWriteOutsideSandbox: Bool {
        let path = "/private/\(UUID().uuidString)"
        do {
            try "test".write(toFile: path, atomically: true, encoding: .utf8)
            try? FileManager.default.removeItem(atPath: path)
            return true
        } catch {
            return false
        }
    }

    private static var canOpenSuspiciousSchemes: Bool {
        guard let url = URL(string: "cydia://package/com.example.package") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }
}
