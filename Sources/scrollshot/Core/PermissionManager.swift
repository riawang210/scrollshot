import AppKit
@preconcurrency import ApplicationServices

final class PermissionManager {
    func requestScreenRecordingIfNeeded() -> Bool {
        if #available(macOS 10.15, *) {
            if CGPreflightScreenCaptureAccess() { return true }
            return CGRequestScreenCaptureAccess()
        }
        return true
    }

    func checkAccessibility() -> Bool {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as NSString: true]
        return AXIsProcessTrustedWithOptions(options)
    }
}
