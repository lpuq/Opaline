import UIKit

// MARK: - History page
//
// Where watch history is kept. By default only on this device; YouTube's
// own history is an opt-in.

extension SettingsViewController {
    var historySections: [Section] {
        [
            Section(
                header: nil,
                footer: "settings.footer.historyDevice".localized,
                rows: [.historySaveOnDevice, .historyClear]
            ),
            Section(
                header: "settings.section.historyYouTube".localized,
                footer: "settings.footer.historyYouTube".localized,
                rows: [.historySendToYouTube]
            )
        ]
    }

    func makeHistoryCell(_ row: Row) -> UITableViewCell? {
        switch row {
        case .historySaveOnDevice:
            return makeToggleCell(
                "settings.row.historySaveOnDevice".localized,
                isOn: HistorySettings.savesOnDevice
            ) {
                HistorySettings.savesOnDevice = $0
            }
        case .historySendToYouTube:
            return makeToggleCell(
                "settings.row.historySendToYouTube".localized,
                isOn: HistorySettings.sendsToYouTube
            ) {
                HistorySettings.sendsToYouTube = $0
            }
        case .historyClear:
            return makeDestructiveCell("settings.row.historyClear".localized)
        default:
            return nil
        }
    }

    func handleHistorySelection(_ row: Row) -> Bool {
        guard row == .historyClear else {
            return false
        }
        confirmClearHistory()
        return true
    }

    private func confirmClearHistory() {
        let alert = UIAlertController(
            title: "settings.history.clearTitle".localized,
            message: "settings.history.clearMessage".localized,
            preferredStyle: .alert
        )
        alert.addAction(
            UIAlertAction(title: "common.cancel".localized, style: .cancel)
        )
        alert.addAction(
            UIAlertAction(
                title: "settings.history.clearConfirm".localized,
                style: .destructive
            ) { _ in
                LocalHistoryStore.shared.removeAll()
                // The progress bars are part of the history too; with
                // YouTube's history on, those belong to the account.
                if HistorySettings.showsLocalHistory {
                    WatchProgressStore.shared.clearAll()
                }
            }
        )
        present(alert, animated: true)
    }
}
