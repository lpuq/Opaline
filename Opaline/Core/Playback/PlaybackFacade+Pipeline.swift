import AVFoundation

extension PlaybackFacade {
    /// Starts watch-history tracking for the active video (cross-cutting;
    /// runs for every source once playback is attached).
    ///
    /// The on-device history and progress are always recorded. YouTube is
    /// only told when `HistorySettings.sendsToYouTube` is on and there is an
    /// account to tell; otherwise the tracker runs local-only.
    func fetchWatchtimeAndTrack() {
        guard let videoId = currentVideoId else {
            return
        }
        onPlaybackStarted?(videoId)
        guard HistorySettings.sendsToYouTube,
              let apiClient = currentApiClient
        else {
            watchtimeTracker.start(videoId: videoId, urls: nil)
            return
        }
        apiClient.fetchWatchtimeURLs(
            videoId: videoId
        ) { [weak self] urls in
            DispatchQueue.main.async {
                // The request can outlive the video: a skip to the next one
                // while it was in flight must not start tracking the old one.
                guard let self, self.currentVideoId == videoId else {
                    return
                }
                self.watchtimeTracker.start(
                    videoId: videoId,
                    urls: urls
                )
            }
        }
    }
}
