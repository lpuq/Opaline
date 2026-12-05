import Foundation

/// The two watch-history switches under Settings → History.
///
/// By default this build keeps watch history on the device only:
/// `LocalHistoryStore` records what you watch, the History tab lists it, and
/// nothing about it is sent to the YouTube account, so the account's own
/// history can stay paused.
enum HistorySettings {
    /// Posted when `sendsToYouTube` flips, so the History tab can switch lists.
    static let modeDidChangeNotification = Notification.Name(
        "HistorySettings.modeDidChange"
    )

    /// Off (default): no watchtime pings to YouTube, no history sync from it,
    /// and the History tab shows the on-device list. On: Opaline's original
    /// behaviour, which needs history enabled on the account.
    static var sendsToYouTube: Bool {
        get {
            UserDefaults.standard.bool(forKey: UserDefaultsKeys.History.sendToYouTube)
        }
        set {
            UserDefaults.standard.set(
                newValue,
                forKey: UserDefaultsKeys.History.sendToYouTube
            )
            NotificationCenter.default.post(
                name: modeDidChangeNotification,
                object: nil
            )
        }
    }

    /// Whether the History tab lists the on-device history.
    static var showsLocalHistory: Bool { !sendsToYouTube }

    /// Off pauses the on-device history: nothing new is added, and what is
    /// already there stays.
    static var savesOnDevice: Bool {
        get {
            UserDefaults.standard.object(
                forKey: UserDefaultsKeys.History.saveOnDevice
            ) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(
                newValue,
                forKey: UserDefaultsKeys.History.saveOnDevice
            )
        }
    }
}
