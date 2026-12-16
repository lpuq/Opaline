import Foundation

/// Playlists kept on this device only, signed in or out. Nothing in here is
/// sent to YouTube.
///
/// One JSON file in Application Support, rewritten off the main thread after
/// every change: playlists change a video at a time, so there is nothing to
/// batch. Main-thread only, like the screens that use it.
final class LocalPlaylistStore {
    static let shared = LocalPlaylistStore()
    static let didChangeNotification = Notification.Name(
        "LocalPlaylistStore.didChange"
    )
    private static let fileName = "LocalPlaylists.json"

    /// Most recently changed first, the way YouTube lists playlists.
    var playlists: [LocalPlaylist] {
        stored.sorted { $0.updatedAt > $1.updatedAt }
    }

    private let fileURL: URL
    private let writeQueue = DispatchQueue(label: "opaline.local-playlists.write")
    private var stored: [LocalPlaylist] = []

    private init() {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        )[0]
        fileURL = base.appendingPathComponent(Self.fileName)
        stored = Self.load(from: fileURL)
        migrateMisfiledPlaylists()
    }

    private static func load(from url: URL) -> [LocalPlaylist] {
        guard let data = try? Data(contentsOf: url) else {
            return []
        }
        do {
            return try JSONDecoder().decode([LocalPlaylist].self, from: data)
        } catch {
            // Set the file aside rather than overwrite it on the next save.
            AppLog.log("LocalPlaylists", "unreadable playlists file: \(error)")
            let aside = url.deletingPathExtension()
                .appendingPathExtension("unreadable.json")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return []
        }
    }

    private static func cleanTitle(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "localPlaylist.untitled".localized : trimmed
    }

    // MARK: - Reading

    func playlist(id: String) -> LocalPlaylist? {
        stored.first { $0.id == id }
    }

    func isSaved(videoId: String) -> Bool {
        stored.contains { $0.contains(videoId: videoId) }
    }

    // MARK: - Playlists

    @discardableResult
    func create(title: String) -> LocalPlaylist {
        let playlist = LocalPlaylist(title: Self.cleanTitle(title))
        stored.append(playlist)
        didChange()
        return playlist
    }

    func rename(id: String, to title: String) {
        update(id: id) { $0.title = Self.cleanTitle(title) }
    }

    func delete(id: String) {
        stored.removeAll { $0.id == id }
        didChange()
    }

    func setSort(_ sort: LocalPlaylistSort, for id: String) {
        update(id: id, touch: false) { $0.sort = sort }
    }

    func setInsertPosition(_ position: LocalPlaylistInsertPosition, for id: String) {
        update(id: id, touch: false) { $0.insertPosition = position }
    }

    // MARK: - Videos

    /// False when the video was already there; the list is left as it was.
    @discardableResult
    func add(_ video: Video, to id: String) -> Bool {
        // A playlist card is not a video; it is saved with `saveLinked`.
        guard video.id.isYouTubeVideoId,
              let playlist = playlist(id: id),
              !playlist.isLinked,
              !playlist.contains(videoId: video.id) else {
            return false
        }
        let entry = LocalPlaylistEntry(video: video.strippedForLocalStorage, addedAt: Date())
        update(id: id) {
            if $0.insertPosition == .top {
                $0.entries.insert(entry, at: 0)
            } else {
                $0.entries.append(entry)
            }
        }
        return true
    }

    func remove(videoId: String, from id: String) {
        update(id: id) { $0.entries.removeAll { $0.video.id == videoId } }
    }

    /// Fills a title or channel a saved video was missing (a link opened
    /// before its page loaded). Writes only when something changed.
    func updateMetadata(_ video: Video) {
        var changed = false
        for index in stored.indices {
            for entryIndex in stored[index].entries.indices
                where stored[index].entries[entryIndex].video.id == video.id {
                let old = stored[index].entries[entryIndex].video
                guard (old.title.isEmpty && !video.title.isEmpty)
                    || (old.channelName.isEmpty && !video.channelName.isEmpty)
                else {
                    continue
                }
                stored[index].entries[entryIndex].video = Video(
                    id: old.id,
                    title: old.title.isEmpty ? video.title : old.title,
                    channelId: old.channelId ?? video.channelId,
                    channelName: old.channelName.isEmpty ? video.channelName : old.channelName,
                    channelAvatarURL: old.channelAvatarURL ?? video.channelAvatarURL,
                    thumbnailURL: old.thumbnailURL,
                    viewCount: old.viewCount ?? video.viewCount,
                    publishedAt: old.publishedAt ?? video.publishedAt,
                    duration: old.duration ?? video.duration,
                    isLive: old.isLive,
                    isShort: old.isShort
                )
                changed = true
            }
        }
        if changed {
            didChange()
        }
    }

    /// Custom order only: indexes are positions in `videos`, which for a
    /// custom playlist is the stored order itself.
    func move(from source: Int, to destination: Int, in id: String) {
        update(id: id) {
            guard $0.sort == .custom,
                  $0.entries.indices.contains(source),
                  $0.entries.indices.contains(destination)
            else {
                return
            }
            let entry = $0.entries.remove(at: source)
            $0.entries.insert(entry, at: destination)
        }
    }

    // MARK: - Private

    /// `touch` moves the playlist to the top of the list; a sort change is
    /// not news, so it leaves it where it was.
    private func update(
        id: String,
        touch: Bool = true,
        _ change: (inout LocalPlaylist) -> Void
    ) {
        guard let index = stored.firstIndex(where: { $0.id == id }) else {
            return
        }
        change(&stored[index])
        if touch {
            stored[index].updatedAt = Date()
        }
        didChange()
    }

    private func didChange() {
        let snapshot = stored
        let url = fileURL
        writeQueue.async {
            do {
                let data = try JSONEncoder().encode(snapshot)
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: url, options: .atomic)
            } catch {
                AppLog.log("LocalPlaylists", "write failed: \(error)")
            }
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }
}

// MARK: - Saved YouTube playlists

extension LocalPlaylistStore {
    func linkedPlaylist(youtubeId: String) -> LocalPlaylist? {
        stored.first { $0.linked?.playlistId == youtubeId }
    }

    /// Adds a YouTube playlist to the library, or hands back the entry it
    /// already has there.
    @discardableResult
    func saveLinked(_ linked: LinkedYouTubePlaylist, title: String) -> LocalPlaylist {
        if let existing = linkedPlaylist(youtubeId: linked.playlistId) {
            return existing
        }
        let playlist = LocalPlaylist(title: Self.cleanTitle(title), linked: linked)
        stored.append(playlist)
        didChange()
        return playlist
    }

    /// Folds in fresh details from YouTube, keeping what this copy knew and
    /// the fresh one does not. Writes only when something changed.
    func refreshLinked(_ fresh: LinkedYouTubePlaylist, title: String?) {
        guard let index = stored.firstIndex(where: {
            $0.linked?.playlistId == fresh.playlistId
        }), let old = stored[index].linked else {
            return
        }
        let merged = LinkedYouTubePlaylist(
            playlistId: old.playlistId,
            ownerName: fresh.ownerName ?? old.ownerName,
            ownerChannelId: fresh.ownerChannelId ?? old.ownerChannelId,
            videoCount: fresh.videoCount ?? old.videoCount,
            thumbnailURL: fresh.thumbnailURL ?? old.thumbnailURL
        )
        let newTitle = title.map(Self.cleanTitle) ?? stored[index].title
        guard merged.ownerName != old.ownerName
            || merged.ownerChannelId != old.ownerChannelId
            || merged.videoCount != old.videoCount
            || merged.thumbnailURL != old.thumbnailURL
            || newTitle != stored[index].title
        else {
            return
        }
        stored[index].linked = merged
        stored[index].title = newTitle
        didChange()
    }

    /// Earlier builds let a YouTube playlist card be saved into a local
    /// playlist as if it were a video, which then could not be played. Each
    /// such entry becomes a saved YouTube playlist of its own.
    private func migrateMisfiledPlaylists() {
        var misfiled: [LocalPlaylistEntry] = []
        for index in stored.indices {
            misfiled += stored[index].entries.filter { !$0.video.id.isYouTubeVideoId }
            stored[index].entries.removeAll { !$0.video.id.isYouTubeVideoId }
        }
        guard !misfiled.isEmpty else {
            return
        }
        for entry in misfiled where linkedPlaylist(youtubeId: entry.video.id) == nil {
            let video = entry.video
            // The fill-in thumbnail for a missing one is built from the id,
            // which for a playlist points at nothing.
            let thumb = video.thumbnailURL.contains(video.id) ? nil : video.thumbnailURL
            let count = video.viewCount.flatMap { Int($0.filter(\.isNumber)) }
            stored.append(LocalPlaylist(
                title: Self.cleanTitle(video.title),
                linked: LinkedYouTubePlaylist(
                    playlistId: video.id,
                    ownerName: nil,
                    ownerChannelId: nil,
                    videoCount: count,
                    thumbnailURL: thumb
                )
            ))
        }
        AppLog.log("LocalPlaylists", "moved \(misfiled.count) playlist card(s) to the library")
        didChange()
    }
}
