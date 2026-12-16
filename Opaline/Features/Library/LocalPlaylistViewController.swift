import UIKit

/// One local playlist: its videos in the chosen order, with the sort, play
/// and edit controls in a gold header above them.
final class LocalPlaylistViewController: UIViewController {
    let playlistId: String
    let channelViewControllerFactory: (String, String) -> UIViewController
    let videoRouter: VideoRouter
    private(set) var playlist: LocalPlaylist?
    var videos: [Video] = []
    let tableView = UITableView()
    private let header = LocalPlaylistHeaderView()
    private let emptyLabel = UILabel()
    private lazy var topBarHider = TopBarAutoHider(owner: self)

    init(
        playlistId: String,
        channelViewControllerFactory: @escaping (String, String) -> UIViewController,
        videoRouter: VideoRouter = .shared
    ) {
        self.playlistId = playlistId
        self.channelViewControllerFactory = channelViewControllerFactory
        self.videoRouter = videoRouter
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Shared with the Library list's swipe-to-delete.
    static func confirmDelete(
        _ playlist: LocalPlaylist,
        from presenter: UIViewController,
        completion: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(
            title: "localPlaylist.delete.title".localized(with: playlist.title),
            message: playlist.isLinked
                ? "youtubePlaylist.delete.message".localized
                : "localPlaylist.delete.message".localized,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "common.cancel".localized, style: .cancel) { _ in
            completion(false)
        })
        alert.addAction(UIAlertAction(title: "common.delete".localized, style: .destructive) { _ in
            LocalPlaylistStore.shared.delete(id: playlist.id)
            completion(true)
        })
        presenter.present(alert, animated: true)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTableView()
        setupEmpty()
        setupHeader()
        for name in [ThemeManager.didChangeNotification, ListStyle.didChangeNotification] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(applyTheme), name: name, object: nil
            )
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storeDidChange),
            name: LocalPlaylistStore.didChangeNotification,
            object: nil
        )
        reload()
        applyTheme()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sizeHeader()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        topBarHider.showBars()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === tableView else {
            return
        }
        topBarHider.handleScroll(scrollView)
    }

    // MARK: - Data

    /// Re-reads the playlist. Leaves the screen if it was deleted.
    func reload() {
        guard let current = LocalPlaylistStore.shared.playlist(id: playlistId) else {
            navigationController?.popViewController(animated: true)
            return
        }
        playlist = current
        title = current.title
        videos = current.videos
        if current.sort != .custom, tableView.isEditing {
            tableView.setEditing(false, animated: true)
        }
        refreshChrome()
        tableView.reloadData()
    }

    /// Header and empty state, without touching the rows.
    func refreshChrome() {
        guard let playlist else {
            return
        }
        title = playlist.title
        header.configure(with: playlist, isReordering: tableView.isEditing)
        emptyLabel.isHidden = !videos.isEmpty
        sizeHeader(force: true)
    }

    @objc
    private func storeDidChange() {
        guard let current = LocalPlaylistStore.shared.playlist(id: playlistId) else {
            navigationController?.popViewController(animated: true)
            return
        }
        playlist = current
        // A move or delete made on this screen is already on screen, and a
        // reload would cut its animation short.
        guard current.videos.map(\.id) != videos.map(\.id) else {
            refreshChrome()
            return
        }
        reload()
    }

    // MARK: - Setup

    private func setupTableView() {
        tableView.register(
            SubscriptionVideoCell.self,
            forCellReuseIdentifier: SubscriptionVideoCell.reuseId
        )
        tableView.dataSource = self
        tableView.delegate = self
        tableView.estimatedRowHeight = 320
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func setupEmpty() {
        emptyLabel.text = "localPlaylist.empty".localized
        emptyLabel.font = UIFont.systemFont(ofSize: 15)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }

    private func setupHeader() {
        header.onPlayAll = { [weak self] in
            self?.play(startingAt: nil, shuffled: false)
        }
        header.onShuffle = { [weak self] in
            self?.play(startingAt: nil, shuffled: true)
        }
        header.onSort = { [weak self] anchor in
            self?.showSortOptions(from: anchor)
        }
        header.onMore = { [weak self] anchor in
            self?.showMoreOptions(from: anchor)
        }
        header.onInsertPosition = { [weak self] position in
            guard let self else {
                return
            }
            LocalPlaylistStore.shared.setInsertPosition(position, for: self.playlistId)
        }
        header.onReorder = { [weak self] in
            self?.toggleReordering()
        }
        tableView.tableHeaderView = header
    }

    /// A table header is sized by its frame, not by Auto Layout: refit it
    /// whenever the width or its content changes.
    private func sizeHeader(force: Bool = false) {
        let width = tableView.bounds.width
        guard width > 0 else {
            return
        }
        let size = header.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        guard force || header.frame.size != CGSize(width: width, height: size.height) else {
            return
        }
        header.frame = CGRect(x: 0, y: 0, width: width, height: size.height)
        tableView.tableHeaderView = header
    }

    @objc
    private func applyTheme() {
        let theme = ThemeManager.shared
        view.backgroundColor = theme.background
        tableView.backgroundColor = theme.background
        tableView.separatorColor = theme.separator
        emptyLabel.textColor = theme.secondaryText
        header.applyTheme()
        tableView.reloadData()
    }
}

// MARK: - ScrollableToTop

extension LocalPlaylistViewController: ScrollableToTop {
    func scrollToTop() {
        topBarHider.showBars()
        tableView.setContentOffset(
            CGPoint(x: 0, y: -tableView.adjustedContentInset.top),
            animated: true
        )
    }
}
