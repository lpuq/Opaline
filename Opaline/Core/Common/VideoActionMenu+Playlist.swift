import UIKit

// MARK: - Playlist actions

/// The playlist picker fetches the add-to-playlist option list (Watch
/// Later is one of its rows) and sends back one of its ready-made
/// actions — see `InnertubeClient+PlaylistEdit.swift`. Mirrors
/// `WatchViewController+Save.swift` without reusing its view-controller
/// state, since this menu can be presented from anywhere.
extension VideoActionMenu {
    static func presentPlaylistPicker(
        for video: Video,
        from presenter: UIViewController,
        anchor: UIView,
        client: PlaylistService = ServiceContainer.playlists,
        engagement: EngagementService = ServiceContainer.engagement
    ) {
        // A playlist card is saved whole, never filed as one video.
        guard video.id.isYouTubeVideoId else {
            saveYouTubePlaylist(playlist(fromCard: video), owner: nil, from: presenter)
            return
        }
        // Local playlists need no account; the account's are added when
        // there is one to ask.
        let present: ([PlaylistAddOption]?) -> Void = { options in
            presentSaveMenu(
                for: video,
                from: presenter,
                anchor: anchor,
                online: OnlinePlaylistChoices(options: options) { option in
                    toggle(option, from: presenter, engagement: engagement)
                }
            )
        }
        guard OAuthClient.shared.isSignedIn else {
            present(nil)
            return
        }
        fetchOptions(videoId: video.id, client: client, completion: present)
    }

    static func removeFromPlaylist(
        _ video: Video,
        playlist: (id: String, title: String),
        from presenter: UIViewController,
        onRemoved: (() -> Void)?,
        client: PlaylistService = ServiceContainer.playlists,
        engagement: EngagementService = ServiceContainer.engagement
    ) {
        if LocalPlaylist.isLocal(id: playlist.id) {
            LocalPlaylistStore.shared.remove(videoId: video.id, from: playlist.id)
            ToastView.show(
                "player.action.removedFrom".localized(with: playlist.title),
                in: presenter.view
            )
            onRemoved?()
            return
        }
        fetchOptions(videoId: video.id, client: client) { options in
            let actions = options?.first { $0.id == playlist.id }?.removeActions
                // ponytail: fallback if this playlist is absent from the
                // response — known shape, same as WatchViewController's own toggle.
                ?? [["action": "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", "removedVideoId": video.id]]
            performEdit(
                playlistId: playlist.id,
                actions: actions,
                engagement: engagement
            ) { success in
                guard success else {
                    showFailed(in: presenter.view)
                    return
                }
                ToastView.show(
                    "player.action.removedFrom".localized(with: playlist.title),
                    in: presenter.view
                )
                onRemoved?()
            }
        }
    }

    private static func toggle(
        _ option: PlaylistAddOption,
        from presenter: UIViewController,
        engagement: EngagementService
    ) {
        let removing = option.isAdded
        let actions = removing ? option.removeActions : option.addActions
        guard !actions.isEmpty else {
            showFailed(in: presenter.view)
            return
        }
        performEdit(
            playlistId: option.id,
            actions: actions,
            engagement: engagement
        ) { success in
            guard success else {
                showFailed(in: presenter.view)
                return
            }
            let key = removing ? "player.action.removedFrom" : "player.action.savedTo"
            ToastView.show(key.localized(with: option.title), in: presenter.view)
        }
    }

    private static func fetchOptions(
        videoId: String,
        client: PlaylistService,
        completion: @escaping ([PlaylistAddOption]?) -> Void
    ) {
        client.fetchAddToPlaylistOptions(videoId: videoId) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let options):
                    completion(options)
                case .failure(let error):
                    AppLog.player("VideoActionMenu: fetch options failed \(error)")
                    completion(nil)
                }
            }
        }
    }

    private static func performEdit(
        playlistId: String,
        actions: [[String: Any]],
        engagement: EngagementService,
        completion: @escaping (Bool) -> Void
    ) {
        engagement.editPlaylist(playlistId: playlistId, actions: actions) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    completion(true)
                case .failure(let error):
                    AppLog.player("VideoActionMenu: edit playlist failed \(error)")
                    completion(false)
                }
            }
        }
    }

    static func showFailed(in view: UIView) {
        ToastView.show("player.action.saveFailed".localized, in: view, isError: true)
    }
}
