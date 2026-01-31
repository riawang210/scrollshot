import AppKit

final class CaptureManager {
    func captureWindow(windowId: UInt32) -> CGImage? {
        CGWindowListCreateImage(
            .null,
            .optionIncludingWindow,
            CGWindowID(windowId),
            [.boundsIgnoreFraming, .bestResolution]
        )
    }
}
