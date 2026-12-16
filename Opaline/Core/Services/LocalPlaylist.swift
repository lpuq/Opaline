import Foundation

/// How a local playlist lists its videos.
enum LocalPlaylistSort: String, Codable, CaseIterable {
    /// The user's own order: drag to rearrange, new videos at the top or the
    /// bottom per `LocalPlaylistInsertPosition`.
    case custom = "custom_order"
    case newestAdded = "added_newest"
    case oldestAdded = "added_oldest"
    case title = "title_az"
    case channel = "channel_az"

    var titleKey: String {
        "localPlaylist.sort.\(rawValue)"
    }
}

/// Where a video saved into a custom-ordered playlist lands.
enum LocalPlaylistInsertPosition: String, Codable {
    case top = "insert_top"
    case bottom = "insert_bottom"
}

struct LocalPlaylistEntry: Codable {
    var video: Video
    var addedAt: Date
}

/// A YouTube playlist saved to the library. Its videos are not copied: they
/// are fetched from YouTube each time it opens, so the list follows whatever
/// its owner does with it.
struct LinkedYouTubePlaylist: Codable {
    let playlistId: String
    var ownerName: String?
    var ownerChannelId: String?
    var videoCount: Int?
    var thumbnailURL: String?
}

extension String {
    /// YouTube video ids are exactly 11 characters; playlist ids (PL…,
    /// OLAK5uy_…, UU…, RD…) are longer. Tells a playlist card that arrived
    /// dressed as a video apart from a real one.
    var isYouTubeVideoId: Bool {
        count == 11
    }
}

/// A playlist kept on this device only. It works signed in or out and is
/// never sent to the YouTube account.
struct LocalPlaylist: Codable {
    /// Every local id carries this prefix, so code that is handed a playlist
    /// id — the "Remove from" menu row — can tell the two kinds apart.
    static let idPrefix = "local-"

    let id: String
    var title: String
    let createdAt: Date
    var updatedAt: Date
    var sort: LocalPlaylistSort
    var insertPosition: LocalPlaylistInsertPosition
    /// Always in custom order; the other sorts are applied on read.
    var entries: [LocalPlaylistEntry]
    /// Set for a saved YouTube playlist, which has no entries of its own.
    var linked: LinkedYouTubePlaylist?

    var videos: [Video] {
        sortedEntries.map(\.video)
    }

    var thumbnailURL: String? {
        linked?.thumbnailURL ?? sortedEntries.first?.video.thumbnailURL
    }

    var isLinked: Bool {
        linked != nil
    }

    private var sortedEntries: [LocalPlaylistEntry] {
        switch sort {
        case .custom:
            return entries
        case .newestAdded:
            return entries.sorted { $0.addedAt > $1.addedAt }
        case .oldestAdded:
            return entries.sorted { $0.addedAt < $1.addedAt }
        case .title:
            return entries.sorted {
                $0.video.title.localizedStandardCompare($1.video.title) == .orderedAscending
            }
        case .channel:
            return entries.sorted { lhs, rhs in
                let order = lhs.video.channelName
                    .localizedStandardCompare(rhs.video.channelName)
                // Within one channel, newest first: what a channel shelf does.
                return order == .orderedSame
                    ? lhs.addedAt > rhs.addedAt
                    : order == .orderedAscending
            }
        }
    }

    init(title: String, linked: LinkedYouTubePlaylist? = nil) {
        id = Self.idPrefix + UUID().uuidString
        self.title = title
        createdAt = Date()
        updatedAt = createdAt
        sort = .custom
        insertPosition = .top
        entries = []
        self.linked = linked
    }

    static func isLocal(id: String) -> Bool {
        id.hasPrefix(idPrefix)
    }

    func contains(videoId: String) -> Bool {
        entries.contains { $0.video.id == videoId }
    }
}
