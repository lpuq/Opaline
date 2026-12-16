import UIKit

// MARK: - Save menu with local playlists

/// The account's side of the save menu: its playlists for this video (nil
/// when there is no account or they did not load) and what a tap does.
struct OnlinePlaylistChoices {
    let options: [PlaylistAddOption]?
    let toggle: (PlaylistAddOption) -> Void
}

/// The text of a name prompt, for creating or renaming a local playlist.
struct PlaylistNamePrompt {
    let title: String
    let message: String?
    let initial: String?
    let confirm: String
}

/// One save menu for both kinds of playlist. Local ones come first, in gold,
/// with a row to start a new one; the account's playlists follow when there
/// is an account and they loaded. Used by every video's "..." menu and by the
/// watch screen's Save button.
extension VideoActionMenu {
    static func presentSaveMenu(
        for video: Video,
        from presenter: UIViewController,
        anchor: UIView,
        online: OnlinePlaylistChoices,
        onLocalChange: (() -> Void)? = nil
    ) {
        var items = localItems(for: video, from: presenter, onChange: onLocalChange)
        if let options = online.options {
            items += options.map { option in
                PlayerMenuItem(
                    title: option.isAdded ? "\u{2713} \(option.title)" : option.title
                ) {
                    online.toggle(option)
                }
            }
        } else if OAuthClient.shared.isSignedIn {
            items.append(PlayerMenuItem(
                title: "localPlaylist.menu.accountUnavailable".localized,
                handler: nil
            ))
        }
        let host = menuHost(presenter)
        PlayerMenuOverlay.show(
            in: host,
            title: "player.action.saveTo".localized,
            items: items,
            style: .themed,
            from: anchor.convert(anchor.bounds, to: host)
        )
    }

    private static func localItems(
        for video: Video,
        from presenter: UIViewController,
        onChange: (() -> Void)?
    ) -> [PlayerMenuItem] {
        let gold = LocalPlaylistStyle.gold
        let ownPlaylists = LocalPlaylistStore.shared.playlists.filter { !$0.isLinked }
        var items = ownPlaylists.map { playlist in
            let saved = playlist.contains(videoId: video.id)
            return PlayerMenuItem(
                title: playlist.title,
                iconName: saved ? "icon_checkmark" : "icon_Square_Stack",
                tint: gold
            ) {
                toggleLocal(video, in: playlist, from: presenter)
                onChange?()
            }
        }
        items.append(PlayerMenuItem(
            title: "localPlaylist.menu.new".localized,
            iconName: "icon_text_append",
            tint: gold
        ) {
            promptNewPlaylist(from: presenter) { playlist in
                LocalPlaylistStore.shared.add(video, to: playlist.id)
                ToastView.show(
                    "player.action.savedTo".localized(with: playlist.title),
                    in: presenter.view
                )
                onChange?()
            }
        })
        return items
    }

    /// Ticked rows remove, as they do for the account's playlists.
    private static func toggleLocal(
        _ video: Video,
        in playlist: LocalPlaylist,
        from presenter: UIViewController
    ) {
        let store = LocalPlaylistStore.shared
        let key: String
        if playlist.contains(videoId: video.id) {
            store.remove(videoId: video.id, from: playlist.id)
            key = "player.action.removedFrom"
        } else {
            store.add(video, to: playlist.id)
            key = "player.action.savedTo"
        }
        ToastView.show(key.localized(with: playlist.title), in: presenter.view)
    }

    /// Asks for a name and creates the playlist. Shared with the Library's
    /// "New local playlist" row.
    static func promptNewPlaylist(
        from presenter: UIViewController,
        created: @escaping (LocalPlaylist) -> Void
    ) {
        let prompt = PlaylistNamePrompt(
            title: "localPlaylist.new.title".localized,
            message: "localPlaylist.new.message".localized,
            initial: nil,
            confirm: "localPlaylist.new.create".localized
        )
        promptPlaylistName(prompt, from: presenter) { name in
            created(LocalPlaylistStore.shared.create(title: name))
        }
    }

    static func promptPlaylistName(
        _ prompt: PlaylistNamePrompt,
        from presenter: UIViewController,
        done: @escaping (String) -> Void
    ) {
        let alert = UIAlertController(
            title: prompt.title,
            message: prompt.message,
            preferredStyle: .alert
        )
        alert.addTextField { field in
            field.text = prompt.initial
            field.placeholder = "localPlaylist.new.placeholder".localized
            field.autocapitalizationType = .sentences
            field.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: "common.cancel".localized, style: .cancel))
        alert.addAction(UIAlertAction(title: prompt.confirm, style: .default) { _ in
            done(alert.textFields?.first?.text ?? "")
        })
        presenter.present(alert, animated: true)
    }
}
