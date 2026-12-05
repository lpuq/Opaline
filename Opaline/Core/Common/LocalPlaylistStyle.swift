import UIKit

/// The gold that marks anything kept on the device rather than in the YouTube
/// account: local playlist rows, their headers and their save-menu entries.
enum LocalPlaylistStyle {
    /// A brighter gold on dark backgrounds, a deeper one on light, so it
    /// keeps its contrast as text in both themes.
    static var gold: UIColor {
        ThemeManager.shared.isDark
            ? UIColor(red: 0.96, green: 0.77, blue: 0.27, alpha: 1)
            : UIColor(red: 0.66, green: 0.48, blue: 0.02, alpha: 1)
    }
}
