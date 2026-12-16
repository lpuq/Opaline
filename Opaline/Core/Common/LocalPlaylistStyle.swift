import UIKit

/// The gold that marks anything kept on the device rather than in the YouTube
/// account: local playlist rows, their headers and their save-menu entries.
/// A saved YouTube playlist wears a red "YouTube" emblem instead: it sits in
/// the library, but its videos are whatever its owner keeps in it.
enum LocalPlaylistStyle {
    /// A brighter gold on dark backgrounds, a deeper one on light, so it
    /// keeps its contrast as text in both themes.
    static var gold: UIColor {
        ThemeManager.shared.isDark
            ? UIColor(red: 0.96, green: 0.77, blue: 0.27, alpha: 1)
            : UIColor(red: 0.66, green: 0.48, blue: 0.02, alpha: 1)
    }

    static let youtubeRed = UIColor(red: 0.9, green: 0.0, blue: 0.0, alpha: 1)

    /// The "▶ YouTube" capsule that marks a playlist synced from YouTube.
    static func makeYouTubeEmblem() -> UILabel {
        let label = BadgeLabel()
        label.text = "\u{25B6}\u{FE0E} YouTube"
        label.font = UIFont.systemFont(ofSize: 10, weight: .bold)
        label.textColor = .white
        label.backgroundColor = youtubeRed
        label.layer.cornerRadius = 4
        label.layer.masksToBounds = true
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        return label
    }
}

/// A label with a little room around its text, for badges.
final class BadgeLabel: UILabel {
    var insets = UIEdgeInsets(top: 2, left: 5, bottom: 2, right: 5)

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(
            width: size.width + insets.left + insets.right,
            height: size.height + insets.top + insets.bottom
        )
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }
}
