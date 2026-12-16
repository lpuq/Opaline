import UIKit

// MARK: - Local playlists section

/// The first section lists the playlists kept on this device, in gold, and
/// ends with a row that starts a new one. It is there signed in or out.
extension PlaylistsViewController {
    static let localSection = 0

    func observeLocalPlaylists() {
        localPlaylists = LocalPlaylistStore.shared.playlists
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(localPlaylistsDidChange),
            name: LocalPlaylistStore.didChangeNotification,
            object: nil
        )
    }

    func isLocalPlaylistRow(_ indexPath: IndexPath) -> Bool {
        indexPath.section == Self.localSection && indexPath.row < localPlaylists.count
    }

    func localCell(for indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: PlaylistCell.reuseId,
            for: indexPath
        ) as? PlaylistCell else {
            return UITableViewCell()
        }
        if isLocalPlaylistRow(indexPath) {
            let playlist = localPlaylists[indexPath.row]
            if playlist.isLinked {
                cell.configureLinked(playlist)
            } else {
                cell.configureLocal(playlist)
            }
        } else {
            cell.configureNewLocalPlaylist()
        }
        return cell
    }

    func didSelectLocal(at indexPath: IndexPath) {
        guard isLocalPlaylistRow(indexPath) else {
            VideoActionMenu.promptNewPlaylist(from: self) { [weak self] playlist in
                self?.openLocal(playlist)
            }
            return
        }
        openLocal(localPlaylists[indexPath.row])
    }

    func styleHeader(_ view: UIView, section: Int) {
        guard let header = view as? UITableViewHeaderFooterView else {
            return
        }
        header.textLabel?.textColor = section == Self.localSection
            ? LocalPlaylistStyle.gold
            : ThemeManager.shared.secondaryText
    }

    func confirmDeleteLocal(at indexPath: IndexPath) {
        guard isLocalPlaylistRow(indexPath) else {
            return
        }
        let playlist = localPlaylists[indexPath.row]
        LocalPlaylistViewController.confirmDelete(playlist, from: self) { [weak self] deleted in
            if !deleted {
                self?.tableView.setEditing(false, animated: true)
            }
        }
    }

    private func openLocal(_ playlist: LocalPlaylist) {
        let targetNav = navigationController?.parent?
            .navigationController ?? navigationController
        targetNav?.pushViewController(viewController(for: playlist), animated: true)
    }

    /// A saved YouTube playlist opens the live playlist, the way any YouTube
    /// playlist does; only its owner and size come from the saved copy.
    private func viewController(for playlist: LocalPlaylist) -> UIViewController {
        guard let linked = playlist.linked else {
            return LocalPlaylistViewController(
                playlistId: playlist.id,
                channelViewControllerFactory: channelViewControllerFactory,
                videoRouter: videoRouter
            )
        }
        return PlaylistVideosViewController(
            playlist: Playlist(
                id: linked.playlistId,
                title: playlist.title,
                description: "",
                thumbnailURL: linked.thumbnailURL,
                itemCount: linked.videoCount
            ),
            service: service,
            channelViewControllerFactory: channelViewControllerFactory,
            videoRouter: videoRouter,
            owner: linked.ownerName.map {
                PlaylistOwner(name: $0, channelId: linked.ownerChannelId)
            }
        )
    }

    @objc
    private func localPlaylistsDidChange() {
        localPlaylists = LocalPlaylistStore.shared.playlists
        tableView.reloadSections(IndexSet(integer: Self.localSection), with: .automatic)
    }
}
