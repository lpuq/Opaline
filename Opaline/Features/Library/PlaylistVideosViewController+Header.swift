import UIKit

// MARK: - Owner, Play all and Save to Library

extension PlaylistVideosViewController {
    /// The library's copy of this playlist, when it has been saved.
    var savedCopy: LocalPlaylist? {
        LocalPlaylistStore.shared.linkedPlaylist(youtubeId: playlist.id)
    }

    /// What the opening screen said, else what the web page said, else what
    /// the library's copy remembers.
    var resolvedOwner: PlaylistOwner? {
        if let owner {
            return owner
        }
        if let info = YouTubePlaylistInfoCache.shared.info(for: playlist.id),
           let name = info.ownerName {
            return PlaylistOwner(name: name, channelId: info.ownerChannelId)
        }
        if let linked = savedCopy?.linked, let name = linked.ownerName {
            return PlaylistOwner(name: name, channelId: linked.ownerChannelId)
        }
        return nil
    }

    func setupYouTubeHeader() {
        header.onPlayAll = { [weak self] in
            self?.playAll()
        }
        header.onSave = { [weak self] in
            self?.toggleSaved()
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(libraryDidChange),
            name: LocalPlaylistStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(listStyleDidChange),
            name: ListStyle.didChangeNotification,
            object: nil
        )
        tableView.tableHeaderView = header
        refreshYouTubeHeader()
        // A saved copy that never learnt its owner (an older build saved it)
        // asks the web page once.
        if owner == nil, let saved = savedCopy, saved.linked?.ownerName == nil {
            fetchInfo { [weak self] _ in
                self?.refreshYouTubeHeader()
            }
        }
    }

    func refreshYouTubeHeader() {
        let info = YouTubePlaylistInfoCache.shared.info(for: playlist.id)
        let saved = savedCopy
        header.configure(
            owner: resolvedOwner?.name,
            videoCount: playlist.itemCount ?? info?.videoCount ?? saved?.linked?.videoCount,
            isSaved: saved != nil,
            hasVideos: !videos.isEmpty
        )
        sizeYouTubeHeader()
        if saved != nil {
            // The library's copy follows the playlist: title, size, owner.
            LocalPlaylistStore.shared.refreshLinked(linkedDetails(info), title: info?.title)
        }
    }

    /// A table header is sized by its frame, not by Auto Layout.
    func sizeYouTubeHeader() {
        let width = tableView.bounds.width
        guard width > 0 else {
            return
        }
        let size = header.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        guard header.frame.size != CGSize(width: width, height: size.height) else {
            return
        }
        header.frame = CGRect(x: 0, y: 0, width: width, height: size.height)
        tableView.tableHeaderView = header
    }

    private func playAll() {
        guard let first = videos.first else {
            return
        }
        play(from: first)
    }

    /// Signed in, the videos carry the playlist and the watch page queues the
    /// rest. Signed out the page comes from the web client, whose queue the
    /// player cannot read, so the loaded videos are handed over as one.
    func play(from video: Video) {
        if !OAuthClient.shared.isSignedIn {
            PlaybackQueue.shared.setQueue(videos, title: playlist.title)
            PlaybackQueue.shared.seekTo(videoId: video.id)
        }
        videoRouter.open(video: video, from: self)
    }

    private func toggleSaved() {
        if let saved = savedCopy {
            LocalPlaylistStore.shared.delete(id: saved.id)
            ToastView.show("youtubePlaylist.removed".localized, in: view)
            return
        }
        let save: (YouTubePlaylistInfo?) -> Void = { [weak self] info in
            guard let self else {
                return
            }
            LocalPlaylistStore.shared.saveLinked(
                self.linkedDetails(info),
                title: info?.title ?? self.playlist.title
            )
            ToastView.show("youtubePlaylist.saved".localized, in: self.view)
        }
        guard resolvedOwner == nil else {
            save(YouTubePlaylistInfoCache.shared.info(for: playlist.id))
            return
        }
        // Owner unknown: one anonymous look at the playlist page first, so
        // the library can say whose playlist it is.
        fetchInfo(completion: save)
    }

    private func fetchInfo(completion: @escaping (YouTubePlaylistInfo?) -> Void) {
        InnertubeClient().fetchPlaylistInfo(playlistId: playlist.id) { info in
            DispatchQueue.main.async {
                completion(info)
            }
        }
    }

    private func linkedDetails(_ info: YouTubePlaylistInfo?) -> LinkedYouTubePlaylist {
        let owner = resolvedOwner
        return LinkedYouTubePlaylist(
            playlistId: playlist.id,
            ownerName: owner?.name ?? info?.ownerName,
            ownerChannelId: owner?.channelId ?? info?.ownerChannelId,
            videoCount: playlist.itemCount ?? info?.videoCount,
            thumbnailURL: playlist.thumbnailURL ?? info?.thumbnailURL ?? videos.first?.thumbnailURL
        )
    }

    @objc
    private func libraryDidChange() {
        refreshYouTubeHeader()
    }

    @objc
    private func listStyleDidChange() {
        tableView.reloadData()
    }
}
