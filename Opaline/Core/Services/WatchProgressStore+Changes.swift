import Foundation

extension WatchProgressStore {
    /// Posted on the main thread when saved positions changed in a way a list
    /// should show: a viewing session ended or is under way behind the mini
    /// player, a row was removed, everything was cleared. Video rows redraw
    /// their progress bar on it.
    static let didChangeNotification = Notification.Name(
        "WatchProgressStore.didChange"
    )

    func notifyChanged() {
        let post = {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
        if Thread.isMainThread {
            post()
        } else {
            DispatchQueue.main.async(execute: post)
        }
    }
}
