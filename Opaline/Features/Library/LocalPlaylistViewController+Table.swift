import UIKit

// MARK: - DataSource / Delegate

extension LocalPlaylistViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        videos.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: SubscriptionVideoCell.reuseId,
            for: indexPath
        ) as? SubscriptionVideoCell else {
            return UITableViewCell()
        }
        cell.isCompact = ListArea.playlists.isCompact
        let video = videos[indexPath.row]
        cell.configure(with: video)
        attachHandlers(to: cell, video: video)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        play(startingAt: videos[indexPath.row], shuffled: false)
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        SubscriptionVideoCell.rowHeight(
            forWidth: tableView.bounds.width,
            title: videos[indexPath.row].title,
            compact: ListArea.playlists.isCompact
        )
    }

    // MARK: Editing

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        true
    }

    func tableView(
        _ tableView: UITableView,
        titleForDeleteConfirmationButtonForRowAt indexPath: IndexPath
    ) -> String? {
        "localPlaylist.remove".localized
    }

    func tableView(
        _ tableView: UITableView,
        commit editingStyle: UITableViewCell.EditingStyle,
        forRowAt indexPath: IndexPath
    ) {
        guard editingStyle == .delete else {
            return
        }
        removeVideo(at: indexPath)
    }

    /// Only a custom order can be rearranged by hand.
    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        playlist?.sort == .custom
    }

    func tableView(
        _ tableView: UITableView,
        moveRowAt sourceIndexPath: IndexPath,
        to destinationIndexPath: IndexPath
    ) {
        moveVideo(from: sourceIndexPath, to: destinationIndexPath)
    }

    // MARK: Cells

    private func attachHandlers(to cell: SubscriptionVideoCell, video: Video) {
        cell.onChannelTap = { [weak self] in
            guard let self, let channelId = video.channelId else {
                return
            }
            let parentNav = self.navigationController?.parent?.navigationController
            let targetNav = parentNav ?? self.navigationController
            targetNav?.pushViewController(
                self.channelViewControllerFactory(channelId, video.channelName),
                animated: true
            )
        }
        cell.onMenuTap = { [weak self] anchor in
            guard let self, let playlist = self.playlist else {
                return
            }
            // A local id: the menu's "Remove from" row edits the local store.
            VideoActionMenu.present(
                video: video,
                from: self,
                anchor: anchor,
                removeFrom: (id: playlist.id, title: playlist.title)
            )
        }
    }
}
