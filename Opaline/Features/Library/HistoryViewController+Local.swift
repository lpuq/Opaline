import UIKit

// MARK: - On-device history

extension HistoryViewController {
    private static func rowSignature(_ video: Video) -> String {
        "\(video.id)|\(video.title)|\(video.channelName)|\(video.thumbnailURL)"
    }

    /// The on-device list or YouTube's, per Settings → History. Runs again
    /// whenever that setting flips.
    func applyHistoryMode() {
        videos = []
        continuationToken = nil
        emptyLabel.isHidden = true
        if HistorySettings.showsLocalHistory {
            reloadLocalHistory()
        } else if OAuthClient.shared.isSignedIn {
            loadFromCacheThenFetch()
        } else {
            spinner.stopAnimating()
            isLoadingInitial = false
            tableView.reloadData()
            showSignInRequired()
        }
    }

    func observeHistoryChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(localHistoryDidChange),
            name: LocalHistoryStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(historyModeDidChange),
            name: HistorySettings.modeDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(listStyleDidChange),
            name: ListStyle.didChangeNotification,
            object: nil
        )
    }

    func reloadLocalHistory() {
        spinner.stopAnimating()
        tableView.refreshControl?.endRefreshing()
        isLoadingInitial = false
        videos = LocalHistoryStore.shared.videos
        continuationToken = nil
        emptyLabel.text = HistorySettings.savesOnDevice
            ? "library.history.localEmpty".localized
            : "library.history.localPaused".localized
        emptyLabel.isHidden = !videos.isEmpty
        tableView.reloadData()
    }

    /// Swipe to delete, on-device list only. YouTube's rows are removed
    /// through the "..." menu, which asks the server.
    func removeFromLocalHistory(at indexPath: IndexPath) {
        let video = videos.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
        emptyLabel.text = "library.history.localEmpty".localized
        emptyLabel.isHidden = !videos.isEmpty
        LocalHistoryStore.shared.remove(videoId: video.id)
        WatchProgressStore.shared.remove(videoId: video.id)
    }

    @objc
    private func localHistoryDidChange() {
        guard HistorySettings.showsLocalHistory else {
            return
        }
        // Skipped when nothing shown changed: a row this screen just deleted
        // is already gone, and a reload would cut its animation short.
        let shown = videos.map(Self.rowSignature)
        guard LocalHistoryStore.shared.videos.map(Self.rowSignature) != shown else {
            return
        }
        reloadLocalHistory()
    }

    @objc
    private func historyModeDidChange() {
        applyHistoryMode()
    }

    @objc
    private func listStyleDidChange() {
        tableView.reloadData()
    }
}
