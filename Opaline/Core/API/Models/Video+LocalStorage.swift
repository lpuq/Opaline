import Foundation

extension Video {
    /// The video as the on-device history and playlists keep it: no YouTube
    /// playlist (opening it plays just the video) and none of the server-side
    /// feedback actions the card arrived with.
    var strippedForLocalStorage: Video {
        Video(
            id: id,
            title: title,
            channelId: channelId,
            channelName: channelName,
            channelAvatarURL: channelAvatarURL,
            thumbnailURL: thumbnailURL.isEmpty
                ? "https://i.ytimg.com/vi/\(id)/hqdefault.jpg"
                : thumbnailURL,
            viewCount: viewCount,
            publishedAt: publishedAt,
            duration: duration,
            isLive: isLive,
            isShort: isShort
        )
    }
}
