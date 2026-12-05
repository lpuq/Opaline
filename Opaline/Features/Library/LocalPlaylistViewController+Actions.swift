import UIKit

// MARK: - Playing, sorting and editing

extension LocalPlaylistViewController {
    /// Plays the playlist as a queue, so autoplay walks it in this order.
    /// `startingAt` nil starts at the top.
    func play(startingAt video: Video?, shuffled: Bool) {
        guard let playlist, !videos.isEmpty else {
            return
        }
        let order = shuffled ? videos.shuffled() : videos
        guard let first = video ?? order.first else {
            return
        }
        // No playlist id: to the player this is a queue built by hand, which
        // it keeps for as long as the videos come from it.
        PlaybackQueue.shared.setQueue(order, title: playlist.title)
        PlaybackQueue.shared.seekTo(videoId: first.id)
        videoRouter.open(video: first, from: self)
    }

    func showSortOptions(from anchor: UIView) {
        guard let playlist else {
            return
        }
        let sheet = UIAlertController(
            title: "localPlaylist.sort.sheetTitle".localized,
            message: nil,
            preferredStyle: .actionSheet
        )
        for sort in LocalPlaylistSort.allCases {
            let title = sort.titleKey.localized
            sheet.addAction(UIAlertAction(
                title: sort == playlist.sort ? "\u{2713} \(title)" : title,
                style: .default
            ) { [weak self] _ in
                guard let self else {
                    return
                }
                LocalPlaylistStore.shared.setSort(sort, for: self.playlistId)
            })
        }
        present(sheet, from: anchor)
    }

    func showMoreOptions(from anchor: UIView) {
        guard let playlist else {
            return
        }
        let sheet = UIAlertController(
            title: playlist.title,
            message: nil,
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(
            title: "localPlaylist.more.rename".localized,
            style: .default
        ) { [weak self] _ in
            self?.rename()
        })
        sheet.addAction(UIAlertAction(
            title: "localPlaylist.more.delete".localized,
            style: .destructive
        ) { [weak self] _ in
            guard let self, let playlist = self.playlist else {
                return
            }
            Self.confirmDelete(playlist, from: self) { _ in }
        })
        present(sheet, from: anchor)
    }

    /// Custom order only: drag handles on, plus delete buttons.
    func toggleReordering() {
        guard playlist?.sort == .custom else {
            return
        }
        tableView.setEditing(!tableView.isEditing, animated: true)
        refreshChrome()
    }

    func removeVideo(at indexPath: IndexPath) {
        let video = videos.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
        LocalPlaylistStore.shared.remove(videoId: video.id, from: playlistId)
    }

    func moveVideo(from source: IndexPath, to destination: IndexPath) {
        let video = videos.remove(at: source.row)
        videos.insert(video, at: destination.row)
        LocalPlaylistStore.shared.move(
            from: source.row,
            to: destination.row,
            in: playlistId
        )
    }

    private func rename() {
        guard let playlist else {
            return
        }
        let prompt = PlaylistNamePrompt(
            title: "localPlaylist.rename.title".localized,
            message: nil,
            initial: playlist.title,
            confirm: "localPlaylist.rename.confirm".localized
        )
        VideoActionMenu.promptPlaylistName(prompt, from: self) { [weak self] name in
            guard let self else {
                return
            }
            LocalPlaylistStore.shared.rename(id: self.playlistId, to: name)
        }
    }

    /// iPad shows action sheets as popovers and needs an anchor for them.
    private func present(_ sheet: UIAlertController, from anchor: UIView) {
        sheet.addAction(UIAlertAction(title: "common.cancel".localized, style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = anchor
            popover.sourceRect = anchor.bounds
        }
        present(sheet, animated: true)
    }
}
