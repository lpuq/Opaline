import UIKit

/// Who a YouTube playlist belongs to, when the screen opening it knows.
struct PlaylistOwner {
    let name: String
    let channelId: String?
}

/// Above a YouTube playlist: the "YouTube" emblem with its owner and size,
/// then Play all and Save to Library. A saved playlist's Save button turns
/// gold, the colour of everything in the library.
final class YouTubePlaylistHeaderView: UIView {
    var onPlayAll: (() -> Void)?
    var onSave: (() -> Void)?

    private let emblem = LocalPlaylistStyle.makeYouTubeEmblem()
    private let infoLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let saveButton = UIButton(type: .system)
    private var isSaved = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(owner: String?, videoCount: Int?, isSaved: Bool, hasVideos: Bool) {
        var parts: [String] = []
        if let owner, !owner.isEmpty {
            parts.append("youtubePlaylist.header.owner".localized(with: owner))
        }
        if let videoCount {
            parts.append("common.videosCount".localized(with: videoCount))
        }
        infoLabel.text = parts.isEmpty
            ? "youtubePlaylist.header.synced".localized
            : parts.joined(separator: " · ")
        self.isSaved = isSaved
        saveButton.setTitle(
            isSaved
                ? "youtubePlaylist.header.saved".localized
                : "youtubePlaylist.header.save".localized,
            for: .normal
        )
        playButton.isEnabled = hasVideos
        playButton.alpha = hasVideos ? 1 : 0.4
        applyTheme()
    }

    func applyTheme() {
        let theme = ThemeManager.shared
        backgroundColor = theme.background
        infoLabel.textColor = theme.secondaryText
        playButton.backgroundColor = LocalPlaylistStyle.youtubeRed
        playButton.setTitleColor(.white, for: .normal)
        let gold = LocalPlaylistStyle.gold
        saveButton.backgroundColor = isSaved ? gold : .clear
        saveButton.setTitleColor(
            isSaved ? (theme.isDark ? .black : .white) : theme.primaryText,
            for: .normal
        )
        saveButton.layer.borderColor = (isSaved ? gold : theme.secondaryText).cgColor
    }

    private func setupViews() {
        infoLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        infoLabel.numberOfLines = 2
        let infoRow = UIStackView(arrangedSubviews: [emblem, infoLabel])
        infoRow.spacing = 8
        infoRow.alignment = .center

        for button in [playButton, saveButton] {
            button.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
            button.layer.cornerRadius = 18
            button.heightAnchor.constraint(equalToConstant: 36).isActive = true
        }
        playButton.setTitle("localPlaylist.header.play".localized, for: .normal)
        saveButton.layer.borderWidth = 1
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        let buttons = UIStackView(arrangedSubviews: [playButton, saveButton])
        buttons.spacing = 8
        buttons.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [infoRow, buttons])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
        ])
    }

    @objc
    private func playTapped() {
        onPlayAll?()
    }

    @objc
    private func saveTapped() {
        onSave?()
    }
}
