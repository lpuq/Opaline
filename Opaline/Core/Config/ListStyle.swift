import UIKit

/// The parts of the app that list videos. Each shows big cards (the default)
/// or compact rows: a small thumbnail with the title and channel beside it,
/// the way the queue panel and NewPipe list them.
enum ListArea: String, CaseIterable {
    case home = "home_feed"
    case subscriptions = "subscriptions_feed"
    case playlists = "playlist_screens"
    case recommendations = "watch_related"
    case channels = "channel_pages"
    case search = "search_results"
    case library = "library_lists"

    var titleKey: String {
        "listStyle.area.\(rawValue)"
    }

    var isCompact: Bool {
        get {
            UserDefaults.standard.bool(forKey: UserDefaultsKeys.ListStyle.compact(rawValue))
        }
        nonmutating set {
            UserDefaults.standard.set(
                newValue,
                forKey: UserDefaultsKeys.ListStyle.compact(rawValue)
            )
            NotificationCenter.default.post(name: ListStyle.didChangeNotification, object: nil)
        }
    }
}

enum ListStyle {
    /// Posted when any area switches between cards and compact rows.
    static let didChangeNotification = Notification.Name("ListStyle.didChange")
    /// A compact row: a 160 pt wide 16:9 thumbnail and 10 pt above and below,
    /// the size `VideoCell` lays out side by side.
    static let compactRowHeight: CGFloat = 110
}
