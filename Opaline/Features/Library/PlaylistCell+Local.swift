import UIKit

// MARK: - Local playlists

/// Local playlists share the row with the account's, marked in gold: a gold
/// frame round the thumbnail and a gold "On this device" line.
extension PlaylistCell {
    private static let emblemTag = 0x59_54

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

    /// A YouTube playlist saved to the library: the red emblem on its
    /// thumbnail and its owner say the list itself lives on YouTube.
    func configureLinked(_ playlist: LocalPlaylist) {
        applyTheme()
        titleLabel.text = playlist.title
        var parts = ["youtubePlaylist.row.prefix".localized]
        if let owner = playlist.linked?.ownerName, !owner.isEmpty {
            parts.append("youtubePlaylist.header.owner".localized(with: owner))
        }
        if let count = playlist.linked?.videoCount {
            parts.append("common.videosCount".localized(with: count))
        }
        countLabel.text = parts.joined(separator: " · ")
        if let urlString = playlist.thumbnailURL, let url = URL(string: urlString) {
            thumb.setImage(url: url)
        } else {
            showGoldIcon("icon_Square_Stack")
        }
        showYouTubeEmblem()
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
        thumb.viewWithTag(Self.emblemTag)?.removeFromSuperview()
        thumb.layer.borderWidth = 0
        thumb.layer.borderColor = nil
        thumb.contentMode = .scaleAspectFill
        thumb.tintColor = nil
        thumb.backgroundColor = nil
    }

    private func showYouTubeEmblem() {
        let emblem = LocalPlaylistStyle.makeYouTubeEmblem()
        emblem.tag = Self.emblemTag
        emblem.translatesAutoresizingMaskIntoConstraints = false
        thumb.addSubview(emblem)
        NSLayoutConstraint.activate([
            emblem.leadingAnchor.constraint(equalTo: thumb.leadingAnchor, constant: 4),
            emblem.bottomAnchor.constraint(equalTo: thumb.bottomAnchor, constant: -4)
        ])
    }

    private func showGoldIcon(_ name: String) {
        thumb.cancel()
        thumb.image = UIImage(named: name)?.withRenderingMode(.alwaysTemplate)
        thumb.tintColor = LocalPlaylistStyle.gold
        thumb.contentMode = .center
        thumb.backgroundColor = LocalPlaylistStyle.gold.withAlphaComponent(0.12)
    }
}
