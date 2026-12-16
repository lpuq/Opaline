import UIKit

// MARK: - Video Lists row (Appearance)

extension SettingsViewController {
    func makeListStyleCell(_ row: Row) -> UITableViewCell? {
        guard row == .listStyle else {
            return nil
        }
        let compact = ListArea.allCases.filter(\.isCompact).count
        let value: String
        switch compact {
        case 0:
            value = "listStyle.summary.cards".localized
        case ListArea.allCases.count:
            value = "listStyle.summary.compact".localized
        default:
            value = "listStyle.summary.mixed".localized(with: compact)
        }
        return makeDisclosureCell("listStyle.title".localized, value: value)
    }

    func handleListStyleSelection(_ row: Row) -> Bool {
        guard row == .listStyle else {
            return false
        }
        navigationController?.pushViewController(
            ListStyleSettingsViewController(),
            animated: true
        )
        return true
    }
}
