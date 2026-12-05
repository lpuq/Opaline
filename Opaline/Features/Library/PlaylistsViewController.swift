import UIKit

final class PlaylistsViewController: UIViewController {
    private let service: PlaylistService
    let channelViewControllerFactory: (
        String,
        String
    ) -> UIViewController
    let videoRouter: VideoRouter
    private var playlists: [Playlist] = []
    /// The on-device playlists, listed above the account's in gold.
    var localPlaylists: [LocalPlaylist] = []
    /// Why the account's section is empty, when it is.
    private var onlineFooter: String?
    let tableView = UITableView()
    private let spinner = UIActivityIndicatorView(style: .white)
    private let emptyLabel = UILabel()
    private lazy var topBarHider = TopBarAutoHider(owner: self)

    init(
        service: PlaylistService,
        channelViewControllerFactory: @escaping (
            String,
            String
        ) -> UIViewController,
        videoRouter: VideoRouter = .shared
    ) {
        self.service = service
        self.channelViewControllerFactory = channelViewControllerFactory
        self.videoRouter = videoRouter
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "library.playlists".localized
        setupTableView()
        setupSpinner()
        setupEmpty()
        applyTheme()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyTheme),
            name: ThemeManager.didChangeNotification,
            object: nil
        )
        observeLocalPlaylists()
        if OAuthClient.shared.isSignedIn {
            loadPlaylists()
        } else {
            spinner.stopAnimating()
            showSignInRequired()
        }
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

    private func setupTableView() {
        tableView.register(
            PlaylistCell.self,
            forCellReuseIdentifier: PlaylistCell.reuseId
        )
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 72
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            tableView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            tableView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            )
        ])
    }

    private func setupSpinner() {
        spinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),
            spinner.centerYAnchor.constraint(
                equalTo: view.centerYAnchor
            )
        ])
        spinner.startAnimating()
    }

    private func setupEmpty() {
        emptyLabel.textColor = .lightGray
        emptyLabel.font = UIFont.systemFont(ofSize: 15)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),
            emptyLabel.centerYAnchor.constraint(
                equalTo: view.centerYAnchor
            ),
            emptyLabel.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 32
            ),
            emptyLabel.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -32
            )
        ])
    }

    /// Local playlists work signed out, so the list stays; only the
    /// account's section says what it is missing.
    private func showSignInRequired() {
        onlineFooter = "library.playlists.signIn".localized
        tableView.reloadData()
    }

    @objc
    private func applyTheme() {
        let theme = ThemeManager.shared
        view.backgroundColor = theme.background
        tableView.backgroundColor = theme.background
        tableView.separatorColor = theme.separator
        tableView.reloadData()
    }

    private func loadPlaylists() {
        service.fetchPlaylists { [weak self] result in
            DispatchQueue.main.async {
                self?.spinner.stopAnimating()
                switch result {
                case .success(let list):
                    self?.playlists = list
                    self?.tableView.reloadData()
                    if list.isEmpty {
                        self?.emptyLabel.text = nil
                        self?.emptyLabel.isHidden = true
                    }
                case .failure:
                    self?.onlineFooter = "library.playlists.loadFailed".localized
                    self?.tableView.reloadData()
                }
            }
        }
    }
}

// MARK: - ScrollableToTop

extension PlaylistsViewController: ScrollableToTop {
    func scrollToTop() {
        topBarHider.showBars()
        tableView.setContentOffset(
            CGPoint(x: 0, y: -tableView.adjustedContentInset.top),
            animated: true
        )
    }
}

// MARK: - DataSource / Delegate

extension PlaylistsViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { 2 }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        section == Self.localSection ? localPlaylists.count + 1 : playlists.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == Self.localSection
            ? "localPlaylist.section.local".localized
            : "localPlaylist.section.youtube".localized
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        section == Self.localSection ? nil : onlineFooter
    }

    func tableView(
        _ tableView: UITableView,
        willDisplayHeaderView view: UIView,
        forSection section: Int
    ) {
        styleHeader(view, section: section)
    }

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        isLocalPlaylistRow(indexPath)
    }

    func tableView(
        _ tableView: UITableView,
        commit editingStyle: UITableViewCell.EditingStyle,
        forRowAt indexPath: IndexPath
    ) {
        guard editingStyle == .delete else {
            return
        }
        confirmDeleteLocal(at: indexPath)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        if indexPath.section == Self.localSection {
            return localCell(for: indexPath)
        }
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: PlaylistCell.reuseId,
            for: indexPath
        ) as? PlaylistCell else {
            return UITableViewCell()
        }
        cell.configure(with: playlists[indexPath.row])
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == Self.localSection {
            didSelectLocal(at: indexPath)
            return
        }
        let playlist = playlists[indexPath.row]
        let targetNav = navigationController?.parent?
            .navigationController ?? navigationController
        targetNav?.pushViewController(
            PlaylistVideosViewController(
                playlist: playlist,
                service: service,
                channelViewControllerFactory: channelViewControllerFactory,
                videoRouter: videoRouter
            ),
            animated: true
        )
    }
}
