import Foundation

/// What youtube.com's playlist page says about the playlist itself.
struct YouTubePlaylistInfo {
    let playlistId: String
    let title: String?
    let ownerName: String?
    let ownerChannelId: String?
    let videoCount: Int?
    let thumbnailURL: String?

    var linked: LinkedYouTubePlaylist {
        LinkedYouTubePlaylist(
            playlistId: playlistId,
            ownerName: ownerName,
            ownerChannelId: ownerChannelId,
            videoCount: videoCount,
            thumbnailURL: thumbnailURL
        )
    }
}

/// The details the last web fetch of each playlist turned up, for screens
/// that asked for its videos through `PlaylistService`, which carries none.
final class YouTubePlaylistInfoCache {
    static let shared = YouTubePlaylistInfoCache()
    private let lock = NSLock()
    private var byId: [String: YouTubePlaylistInfo] = [:]

    func info(for playlistId: String) -> YouTubePlaylistInfo? {
        lock.lock()
        defer { lock.unlock() }
        return byId[playlistId]
    }

    func store(_ info: YouTubePlaylistInfo) {
        lock.lock()
        byId[info.playlistId] = info
        lock.unlock()
    }
}

// MARK: - Playlists as a signed-out browser sees them

extension InnertubeClient {
    /// A playlist's videos from the WEB client, without an account. Public
    /// and unlisted playlists open signed out this way; the signed-in path
    /// goes through the TV client, which also reaches private ones.
    func executeWebPlaylistFetch(
        playlistId: String,
        continuation: String?,
        completion: @escaping (Result<FeedPage, Error>) -> Void
    ) {
        var body = webContext
        if let continuation {
            body[JSONKey.continuation] = continuation
        } else {
            body[JSONKey.browseId] = "VL\(playlistId)"
        }
        execute(
            urlString: "\(baseURL)\(InnertubeEndpoint.browse)",
            body: body,
            headers: anonHeaders(),
            logTag: "webPlaylist(\(playlistId))"
        ) { json -> FeedPage? in
            if continuation == nil, let info = Self.webPlaylistInfo(json, playlistId: playlistId) {
                YouTubePlaylistInfoCache.shared.store(info)
            }
            let items = Self.webPlaylistItems(json)
            let videos = items.compactMap { Self.webPlaylistVideo($0, playlistId: playlistId) }
            let next = items.lazy.compactMap(Self.webContinuationToken).first
            AppLog.innertube(
                "web playlist \(playlistId): \(videos.count) videos cont=\(next != nil)"
            )
            return videos.isEmpty && next == nil
                ? nil
                : FeedPage(videos: videos, continuation: next)
        } completion: { completion($0) }
    }

    /// Only the details: owner, count, thumbnail. For saving a playlist
    /// whose screen opened without them. One anonymous request.
    func fetchPlaylistInfo(
        playlistId: String,
        completion: @escaping (YouTubePlaylistInfo?) -> Void
    ) {
        if let cached = YouTubePlaylistInfoCache.shared.info(for: playlistId) {
            completion(cached)
            return
        }
        executeWebPlaylistFetch(playlistId: playlistId, continuation: nil) { _ in
            completion(YouTubePlaylistInfoCache.shared.info(for: playlistId))
        }
    }
}

// MARK: - Web playlist parsing

extension InnertubeClient {
    /// First page: the list sits in the first item section; later pages
    /// append straight to it.
    static func webPlaylistItems(_ json: [String: Any]) -> [[String: Any]] {
        if let appended = (json["onResponseReceivedActions"] as? [[String: Any]])?
            .first?.digArray("appendContinuationItemsAction", "continuationItems") {
            return appended
        }
        let tab = json.digDict(JSONKey.contents, "twoColumnBrowseResultsRenderer", "tabs", 0)
        let list = tab?.digDict("tabRenderer", JSONKey.content, RendererKey.sectionList)
        let sections = list?.digArray(JSONKey.contents) ?? []
        return sections.lazy.compactMap {
            $0.digArray("itemSectionRenderer", JSONKey.contents)
        }.first ?? []
    }

    static func webPlaylistVideo(_ item: [String: Any], playlistId: String) -> Video? {
        guard let lockup = item["lockupViewModel"] as? [String: Any],
              (lockup["contentType"] as? String ?? "LOCKUP_CONTENT_TYPE_VIDEO")
                == "LOCKUP_CONTENT_TYPE_VIDEO",
              let base = parseLockupVideo(lockup)
        else {
            return nil
        }
        // The channel line is the first part of the first metadata row.
        let lockupMeta = lockup.digDict("metadata", "lockupMetadataViewModel")
        let rows = lockupMeta?.digDict("metadata", "contentMetadataViewModel")
        let owner = rows?.digDict("metadataRows", 0, "metadataParts", 0, "text")
        let tap = owner?.digDict("commandRuns", 0, "onTap", "innertubeCommand")
        let channelId = tap?.digString("browseEndpoint", JSONKey.browseId)
        // Tagged with the playlist, so opening one plays the rest after it.
        return Video(
            id: base.id,
            title: base.title,
            channelId: channelId,
            channelName: owner?["content"] as? String ?? base.channelName,
            channelAvatarURL: nil,
            thumbnailURL: base.thumbnailURL,
            viewCount: base.viewCount,
            publishedAt: base.publishedAt,
            duration: base.duration,
            isLive: base.isLive,
            playlistId: playlistId
        )
    }

    static func webContinuationToken(_ item: [String: Any]) -> String? {
        let model = item["continuationItemViewModel"] as? [String: Any]
        let command = model?.digDict("continuationCommand", "innertubeCommand")
        return command?.digString("continuationCommand", "token")
            ?? VideoRendererParserChain.continuation(from: item)
    }

    static func webPlaylistInfo(_ json: [String: Any], playlistId: String) -> YouTubePlaylistInfo? {
        let sidebar = json.digArray("sidebar", "playlistSidebarRenderer", "items") ?? []
        let primary = sidebar.lazy.compactMap {
            $0["playlistSidebarPrimaryInfoRenderer"] as? [String: Any]
        }.first
        let owner = sidebar.lazy.compactMap {
            $0.digDict("playlistSidebarSecondaryInfoRenderer", "videoOwner", "videoOwnerRenderer")
        }.first
        let title = json.digString("metadata", "playlistMetadataRenderer", JSONKey.title)
        guard primary != nil || title != nil else {
            return nil
        }
        let countText = simpleText(from: primary?.digArray("stats")?.first)
        let thumbs = primary?.digArray(
            "thumbnailRenderer", "playlistVideoThumbnailRenderer", "thumbnail", "thumbnails"
        )
        return YouTubePlaylistInfo(
            playlistId: playlistId,
            title: title,
            ownerName: simpleText(from: owner?[JSONKey.title]),
            ownerChannelId: owner?.digString(
                "navigationEndpoint", "browseEndpoint", JSONKey.browseId
            ),
            videoCount: countText.flatMap { Int($0.filter(\.isNumber)) },
            thumbnailURL: thumbs?.last?["url"] as? String
        )
    }
}
