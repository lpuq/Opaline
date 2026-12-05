import Foundation

/// Records YouTube watch history by pinging
/// playbackTracking URLs from an authenticated TV player
/// response, using the same parameters as yt-dlp
/// --mark-watched.
///
/// Started without URLs it runs local-only: the position still goes to
/// `WatchProgressStore` and `LocalHistoryStore`, and nothing goes to YouTube.
/// That is how it runs whenever `HistorySettings.sendsToYouTube` is off.
final class WatchtimeTracker {
    /// How often the position is saved on the device. Short on purpose: the
    /// tick is two in-memory writes, and whatever played since the last one
    /// is all that can be lost if the player is gone before `stop()` runs.
    private static let tickInterval: TimeInterval = 2
    /// The first watchtime ping goes to YouTube this far into the session.
    private static let firstReportDelay: TimeInterval = 15
    /// How often the position actually goes to YouTube. The local resume
    /// position still moves on every tick because that costs nothing, but a
    /// two-hour video woke the radio 488 times to report a position the server
    /// does not keep at that resolution.
    private static let reportInterval: TimeInterval = 60
    /// How often lists behind the mini player are told to redraw their bars.
    private static let notifyInterval: TimeInterval = 10
    // Client playback nonce — YouTube dedupes stats by it, so a
    // fresh value is required per playback or history entries for
    // subsequent videos (autoplay/related) are silently dropped.
    private var cpn: String = PlaybackNonce.make()
    private let transport: HTTPTransport
    private var pingTimer: Timer?
    private var urls: WatchtimeURLs?
    private var videoId: String?
    private var sessionStart: Date?
    private var lastPingedPosition: TimeInterval?
    private var lastReported: Date?
    /// The last position and duration the player reported. `stop()` falls
    /// back on them: closing the screen or switching videos detaches the
    /// player before the tracker is stopped, and a detached player reads 0,
    /// which used to throw away everything since the last tick.
    private var lastKnownPosition: TimeInterval = 0
    private var lastKnownDuration: TimeInterval = 0
    private var lastNotified = Date.distantPast

    /// Provides current playback position (seconds).
    /// Set by the host view controller before or after start().
    var timeProvider: (() -> TimeInterval)?
    /// Provides the item's duration (seconds), for the local
    /// progress fraction. Set alongside `timeProvider`.
    var durationProvider: (() -> TimeInterval)?

    init(transport: HTTPTransport = ServiceContainer.transport) {
        self.transport = transport
    }

    func start(videoId: String, urls: WatchtimeURLs?) {
        stop()
        cpn = PlaybackNonce.make()
        self.videoId = videoId
        self.urls = urls
        sessionStart = Date()
        if let urls {
            sendPlaybackPing(urls: urls)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else {
                return
            }
            pingTimer = Timer.scheduledTimer(
                withTimeInterval: Self.tickInterval,
                repeats: true
            ) { [weak self] _ in
                self?.tick()
            }
        }
        AppLog.log(
            "Watchtime",
            "tracker started \(videoId)\(urls == nil ? " (local only)" : "")"
        )
    }

    func stop() {
        if videoId != nil {
            sendFinalPing()
        }
        pingTimer?.invalidate()
        pingTimer = nil
        urls = nil
        videoId = nil
        sessionStart = nil
        lastPingedPosition = nil
        lastReported = nil
        lastKnownPosition = 0
        lastKnownDuration = 0
        lastNotified = .distantPast
    }

    // MARK: - Private

    private func currentPosition() -> TimeInterval {
        timeProvider?() ?? 0
    }

    /// Remembers what the player reports while it is still there to ask.
    private func noteKnown(position: TimeInterval) {
        lastKnownPosition = position
        let duration = durationProvider?() ?? 0
        if duration.isFinite, duration > 0 {
            lastKnownDuration = duration
        }
    }

    /// Mirrors the position we just reported into the local store, so
    /// reopening the video resumes where this device left off instead
    /// of where the server's last sync thought it was.
    private func recordLocalProgress(_ position: TimeInterval) {
        guard let videoId, lastKnownDuration > 0, position > 0 else {
            return
        }
        let fraction = min(position / lastKnownDuration, 1)
        WatchProgressStore.shared.setLocalFraction(
            videoId: videoId,
            fraction: fraction
        )
        LocalHistoryStore.shared.updateProgress(
            videoId: videoId,
            fraction: fraction
        )
    }

    private func sendPlaybackPing(urls: WatchtimeURLs) {
        let pos = currentPosition()
        let extra = "ver=2&cpn=\(cpn)&cmt=\(fmt(pos))&el=detailpage"
        fire(baseURL: urls.playbackURL, extra: extra)
    }

    private func tick() {
        guard videoId != nil else {
            return
        }
        let pos = currentPosition()
        // A paused video is still a loaded video, and the timer keeps firing
        // for as long as the screen is open — an app left on a pause overnight
        // was reporting the same second four times a minute. Nothing to report
        // means nothing to send.
        guard pos > 0, pos != lastPingedPosition else {
            return
        }
        lastPingedPosition = pos
        noteKnown(position: pos)
        recordLocalProgress(pos)
        if Date().timeIntervalSince(lastNotified) >= Self.notifyInterval {
            lastNotified = Date()
            WatchProgressStore.shared.notifyChanged()
        }
        sendWatchtimePingIfDue(pos)
    }

    private func sendWatchtimePingIfDue(_ pos: TimeInterval) {
        guard let urls, let sessionStart else {
            return
        }
        // Whatever is not reported now is carried by the next ping or by the
        // final one on close: each carries the absolute position, not a delta.
        let now = Date()
        let due = lastReported.map { now.timeIntervalSince($0) >= Self.reportInterval }
            ?? (now.timeIntervalSince(sessionStart) >= Self.firstReportDelay)
        guard due else {
            return
        }
        lastReported = now
        let extra = "ver=2&cpn=\(cpn)"
            + "&cmt=\(fmt(pos))&el=detailpage"
            + "&st=0&et=\(fmt(pos))"
        fire(baseURL: urls.watchtimeURL, extra: extra)
        AppLog.log(
            "Watchtime",
            "watchtime ping sent pos=\(Int(pos))s"
        )
    }

    private func sendFinalPing() {
        let live = currentPosition()
        if live > 0 {
            noteKnown(position: live)
        }
        let pos = lastKnownPosition
        guard pos > 0 else {
            return
        }
        recordLocalProgress(pos)
        WatchProgressStore.shared.notifyChanged()
        guard let urls else {
            return
        }
        let extra = "ver=2&cpn=\(cpn)"
            + "&cmt=\(fmt(pos))&el=detailpage"
            + "&st=0&et=\(fmt(pos))"
        fire(baseURL: urls.watchtimeURL, extra: extra)
        AppLog.log(
            "Watchtime",
            "final ping pos=\(Int(pos))s"
        )
    }

    private func fmt(_ seconds: TimeInterval) -> String {
        String(format: "%.3f", max(0, seconds))
    }

    private func fire(baseURL: String, extra: String) {
        let sep = baseURL.contains("?") ? "&" : "?"
        let urlStr = baseURL + sep + extra
        guard let url = URL(string: urlStr) else {
            return
        }
        OAuthClient.shared.validToken { [weak self] result in
            var headers: [String: String] = [:]
            if case let .success(token) = result {
                headers[HTTPHeader.authorization] = "Bearer \(token)"
            }
            self?.transport.send(
                HTTPRequest(method: .get, url: url, headers: headers),
                cancellationToken: nil
            ) { result in
                let code = (try? result.get().status) ?? 0
                AppLog.log("Watchtime", "ping response \(code)")
            }
        }
    }
}
