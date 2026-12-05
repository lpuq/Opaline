import UIKit

// MARK: - Local playlists

/// Local playlists share the row with the account's, marked in gold: a gold
/// frame round the thumbnail and a gold "On this device" line.
extension PlaylistCell {
    func configureLocal(_ playlist: LocalPlaylist) {
        applyTheme()
        let gold = LocalPlaylistStyle.gold
        titleLabel.text = playlist.title
        countLabel.text = "localPlaylist.row.subtitle".localized(
            with: "common.videosCount".localized(with: playlist.entries.count)
        )
        countLabel.textColor = gold
        thumb.layer.borderWidth = 2
        thumb.layer.borderColor = gold.cgColor
        if let urlString = playlist.thumbnailURL, let url = URL(string: urlString) {
            thumb.contentMode = .scaleAspectFill
            thumb.setImage(url: url)
        } else {
            showGoldIcon("icon_Square_Stack")
        }
    }

    /// The row that starts a new local playlist.
    func configureNewLocalPlaylist() {
        applyTheme()
        let gold = LocalPlaylistStyle.gold
        titleLabel.text = "localPlaylist.menu.new".localized
        titleLabel.textColor = gold
        countLabel.text = "localPlaylist.row.newSubtitle".localized
        thumb.layer.borderWidth = 2
        thumb.layer.borderColor = gold.withAlphaComponent(0.5).cgColor
        showGoldIcon("icon_text_append")
    }

    func resetLocalStyle() {
        thumb.layer.borderWidth = 0
        thumb.layer.borderColor = nil
        thumb.contentMode = .scaleAspectFill
        thumb.tintColor = nil
        thumb.backgroundColor = nil
    }

    private func showGoldIcon(_ name: String) {
        thumb.cancel()
        thumb.image = UIImage(named: name)?.withRenderingMode(.alwaysTemplate)
        thumb.tintColor = LocalPlaylistStyle.gold
        thumb.contentMode = .center
        thumb.backgroundColor = LocalPlaylistStyle.gold.withAlphaComponent(0.12)
    }
}
