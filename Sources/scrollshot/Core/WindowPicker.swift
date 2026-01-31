import Foundation
import ApplicationServices

final class WindowPicker {
    func listWindows() -> [WindowInfo] {
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let windows = infoList.compactMap { dict -> WindowInfo? in
            guard
                let id = dict[kCGWindowNumber as String] as? UInt32,
                let owner = dict[kCGWindowOwnerName as String] as? String
            else { return nil }

            let title = dict[kCGWindowName as String] as? String ?? ""
            return WindowInfo(id: id, title: title, ownerName: owner)
        }

        return windows
    }
}
