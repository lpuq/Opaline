import UIKit

/// The controls above a local playlist: a gold "On this device" line, then
/// Play all / Shuffle / Sort / More, and, in custom order only, where new
/// videos go plus the Reorder switch.
final class LocalPlaylistHeaderView: UIView {
    var onPlayAll: (() -> Void)?
    var onShuffle: (() -> Void)?
    var onSort: ((UIView) -> Void)?
    var onMore: ((UIView) -> Void)?
    var onInsertPosition: ((LocalPlaylistInsertPosition) -> Void)?
    var onReorder: (() -> Void)?

    private let infoLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let shuffleButton = UIButton(type: .system)
    private let sortButton = UIButton(type: .system)
    private let moreButton = UIButton(type: .system)
    private let customRow = UIStackView()
    private let insertLabel = UILabel()
    private let insertControl = UISegmentedControl(items: [
        "localPlaylist.insert.top".localized,
        "localPlaylist.insert.bottom".localized
    ])
    private let reorderButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with playlist: LocalPlaylist, isReordering: Bool) {
        let count = "common.videosCount".localized(with: playlist.entries.count)
        infoLabel.text = "localPlaylist.header.info".localized(
            with: count, playlist.sort.titleKey.localized
        )
        let hasVideos = !playlist.entries.isEmpty
        playButton.isEnabled = hasVideos
        // A filled button does not dim by itself when disabled.
        playButton.alpha = hasVideos ? 1 : 0.4
        shuffleButton.isEnabled = hasVideos
        customRow.isHidden = playlist.sort != .custom
        insertControl.selectedSegmentIndex = playlist.insertPosition == .top ? 0 : 1
        reorderButton.isEnabled = playlist.entries.count > 1 || isReordering
        reorderButton.setTitle(
            isReordering ? "common.done".localized : "localPlaylist.header.reorder".localized,
            for: .normal
        )
        applyTheme()
    }

    func applyTheme() {
        let gold = LocalPlaylistStyle.gold
        let theme = ThemeManager.shared
        backgroundColor = theme.background
        infoLabel.textColor = gold
        insertLabel.textColor = theme.secondaryText
        playButton.backgroundColor = gold
        playButton.setTitleColor(theme.isDark ? .black : .white, for: .normal)
        for button in [shuffleButton, sortButton, moreButton, reorderButton] {
            button.tintColor = gold
            button.layer.borderColor = gold.cgColor
        }
        insertControl.tintColor = gold
        if #available(iOS 13.0, *) {
            insertControl.selectedSegmentTintColor = gold
            insertControl.setTitleTextAttributes(
                [.foregroundColor: theme.isDark ? UIColor.black : UIColor.white],
                for: .selected
            )
            insertControl.setTitleTextAttributes(
                [.foregroundColor: theme.primaryText],
                for: .normal
            )
        }
    }

    // MARK: - Setup

    private func setupViews() {
        infoLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        infoLabel.numberOfLines = 0
        insertLabel.font = UIFont.systemFont(ofSize: 13)
        insertLabel.text = "localPlaylist.header.newAt".localized
        insertLabel.setContentHuggingPriority(.required, for: .horizontal)
        setupButtons()

        let buttons = UIStackView(
            arrangedSubviews: [playButton, shuffleButton, sortButton, moreButton]
        )
        buttons.spacing = 8
        buttons.distribution = .fillProportionally
        customRow.addArrangedSubview(insertLabel)
        customRow.addArrangedSubview(insertControl)
        customRow.addArrangedSubview(reorderButton)
        customRow.spacing = 8
        customRow.alignment = .center

        let stack = UIStackView(arrangedSubviews: [infoLabel, buttons, customRow])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            playButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    private func setupButtons() {
        style(
            playButton,
            title: "localPlaylist.header.play".localized,
            action: #selector(playTapped)
        )
        style(
            shuffleButton,
            title: "localPlaylist.header.shuffle".localized,
            action: #selector(shuffleTapped)
        )
        style(
            sortButton,
            title: "localPlaylist.header.sort".localized,
            action: #selector(sortTapped)
        )
        style(moreButton, title: "\u{2022}\u{2022}\u{2022}", action: #selector(moreTapped))
        style(reorderButton, title: nil, action: #selector(reorderTapped))
        moreButton.accessibilityLabel = "localPlaylist.header.more".localized
        playButton.layer.borderWidth = 0
        insertControl.addTarget(self, action: #selector(insertChanged), for: .valueChanged)
    }

    private func style(_ button: UIButton, title: String?, action: Selector) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        button.layer.cornerRadius = 18
        button.layer.borderWidth = 1
        button.contentEdgeInsets = UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    // MARK: - Actions

    @objc
    private func playTapped() {
        onPlayAll?()
    }

    @objc
    private func shuffleTapped() {
        onShuffle?()
    }

    @objc
    private func sortTapped() {
        onSort?(sortButton)
    }

    @objc
    private func moreTapped() {
        onMore?(moreButton)
    }

    @objc
    private func reorderTapped() {
        onReorder?()
    }

    @objc
    private func insertChanged() {
        onInsertPosition?(insertControl.selectedSegmentIndex == 0 ? .top : .bottom)
    }
}
