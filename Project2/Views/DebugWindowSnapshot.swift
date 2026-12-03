#if DEBUG && os(macOS)
import AppKit

/// Debug builds on the Mac: `-snapshotAfter <seconds>` saves an image of the
/// app's window to its temporary folder (as `window-<n>.png`), used to check
/// layouts without needing screen-recording permission.
enum DebugWindowSnapshot {
    @MainActor
    static func scheduleIfRequested() {
        let delay = UserDefaults.standard.double(forKey: "snapshotAfter")
        guard delay > 0 else { return }
        for (index, seconds) in [delay, delay + 4].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                guard let view = NSApp.windows.first(where: \.isVisible)?.contentView?.superview,
                      let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
                view.cacheDisplay(in: view.bounds, to: bitmap)
                let url = FileManager.default.temporaryDirectory.appending(path: "window-\(index + 1).png")
                try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
            }
        }
    }
}
#endif
