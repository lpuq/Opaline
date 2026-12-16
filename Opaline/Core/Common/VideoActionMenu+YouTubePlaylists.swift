import UIKit

// MARK: - Saving a YouTube playlist to the library

/// A YouTube playlist is saved whole, as a library entry of its own that
/// fetches its videos from YouTube; it never goes into a local playlist as
/// if it were one video.
extension VideoActionMenu {
    /// The "..." menu of a playlist card: save it to the library (or take it
    /// out again) and share it.
    static func presentYouTubePlaylistMenu(
        _ playlist: Playlist,
        owner: PlaylistOwner?,
        from presenter: UIViewController,
        anchor: UIView
    ) {
        let items = [
            libraryItem(for: playlist, owner: owner, from: presenter),
            PlayerMenuItem(
                title: "player.action.share".localized,
                iconName: "icon_share"
            ) {
                sharePlaylist(playlist, from: presenter, anchor: anchor)
            }
        ]
        let host = menuHost(presenter)
        PlayerMenuOverlay.show(
            in: host,
            title: playlist.title,
            items: items,
            style: .themed,
            from: anchor.convert(anchor.bounds, to: host)
        )
    }

    private static func libraryItem(
        for playlist: Playlist,
        owner: PlaylistOwner?,
        from presenter: UIViewController
    ) -> PlayerMenuItem {
        let saved = LocalPlaylistStore.shared.linkedPlaylist(youtubeId: playlist.id)
        return PlayerMenuItem(
            title: saved == nil
                ? "youtubePlaylist.header.save".localized
                : "youtubePlaylist.menu.remove".localized,
            iconName: saved == nil ? "icon_bookmark" : "icon_minus_circle",
            tint: LocalPlaylistStyle.gold
        ) {
            if let saved {
                LocalPlaylistStore.shared.delete(id: saved.id)
                ToastView.show("youtubePlaylist.removed".localized, in: presenter.view)
            } else {
                saveYouTubePlaylist(playlist, owner: owner, from: presenter)
            }
        }
    }

    /// Saves it straight away when the owner is known, otherwise after one
    /// anonymous look at the playlist page, so the library can say whose
    /// playlist it is.
    static func saveYouTubePlaylist(
        _ playlist: Playlist,
        owner: PlaylistOwner?,
        from presenter: UIViewController
    ) {
        let save: (YouTubePlaylistInfo?) -> Void = { info in
            LocalPlaylistStore.shared.saveLinked(
                LinkedYouTubePlaylist(
                    playlistId: playlist.id,
                    ownerName: owner?.name ?? info?.ownerName,
                    ownerChannelId: owner?.channelId ?? info?.ownerChannelId,
                    videoCount: playlist.itemCount ?? info?.videoCount,
                    thumbnailURL: playlist.thumbnailURL ?? info?.thumbnailURL
                ),
                title: playlist.title
            )
            ToastView.show("youtubePlaylist.saved".localized, in: presenter.view)
        }
        guard owner == nil else {
            save(nil)
            return
        }
        InnertubeClient().fetchPlaylistInfo(playlistId: playlist.id) { info in
            DispatchQueue.main.async {
                save(info)
            }
        }
    }

    /// A playlist card that reached the video menu dressed as a video: its
    /// id is the playlist's.
    static func playlist(fromCard video: Video) -> Playlist {
        Playlist(
            id: video.id,
            title: video.title,
            description: "",
            thumbnailURL: video.thumbnailURL.isEmpty || video.thumbnailURL.contains(video.id)
                ? nil
                : video.thumbnailURL,
            itemCount: video.viewCount.flatMap { Int($0.filter(\.isNumber)) }
        )
    }

    private static func sharePlaylist(
        _ playlist: Playlist,
        from presenter: UIViewController,
        anchor: UIView
    ) {
        guard let url = URL(string: "https://www.youtube.com/playlist?list=\(playlist.id)") else {
            return
        }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        anchorPopover(activity, to: anchor)
        presenter.present(activity, animated: true)
    }
}
