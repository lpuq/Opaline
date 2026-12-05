import UIKit

/// One video in the on-device watch history.
struct LocalHistoryEntry: Codable {
    var video: Video
    var watchedAt: Date
    /// How far this device got through the video, 0...1. Nil until the
    /// first progress tick.
    var fraction: Double?
}

/// Watch history kept on this device only, in place of the YouTube account's
/// history. Nothing in here is sent anywhere.
///
/// Newest first, one row per video: watching a video again moves it back to
/// the top. Kept as one JSON file in Application Support, so it survives app
/// updates and goes away with the app.
final class LocalHistoryStore {
    static let shared = LocalHistoryStore()
    static let didChangeNotification = Notification.Name(
        "LocalHistoryStore.didChange"
    )

    private static let maxEntries = 5_000
    /// Progress ticks arrive every 15s while a video plays; the file is
    /// rewritten at most this often for them.
    private static let writeDelay: TimeInterval = 10
    private static let fileName = "LocalWatchHistory.json"

    /// Everything in the history, newest first.
    var videos: [Video] {
        lock.lock()
        defer { lock.unlock() }
        return entries.map(\.video)
    }

    private let fileURL: URL
    /// Guards `entries` and `fractions`. Never post notifications or touch
    /// the disk while holding it.
    private let lock = NSLock()
    private var entries: [LocalHistoryEntry] = []
    /// `entries`' progress by video id, so feed cells can look it up without
    /// walking the whole list.
    private var fractions: [String: Double] = [:]
    private let persistQueue = DispatchQueue(label: "opaline.local-history.persist")
    /// Only touched on `persistQueue`.
    private var pendingWrite: DispatchWorkItem?

    private init() {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        )[0]
        fileURL = base.appendingPathComponent(Self.fileName)
        entries = Self.load(from: fileURL)
        for entry in entries {
            fractions[entry.video.id] = entry.fraction
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
    }

    private static func load(from url: URL) -> [LocalHistoryEntry] {
        guard let data = try? Data(contentsOf: url) else {
            return []
        }
        do {
            return try JSONDecoder().decode([LocalHistoryEntry].self, from: data)
        } catch {
            // Set the file aside rather than overwrite it with an empty list
            // on the next write.
            AppLog.log("LocalHistory", "unreadable history file: \(error)")
            let aside = url.deletingPathExtension()
                .appendingPathExtension("unreadable.json")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return []
        }
    }

    /// A deep link starts with only an id and the watch page fills in the
    /// title and channel; the card a video was opened from carries the
    /// thumbnail and duration. Keep whichever side has each field.
    private static func merged(_ old: Video, with new: Video) -> Video {
        Video(
            id: old.id,
            title: new.title.isEmpty ? old.title : new.title,
            channelId: new.channelId ?? old.channelId,
            channelName: new.channelName.isEmpty ? old.channelName : new.channelName,
            channelAvatarURL: new.channelAvatarURL ?? old.channelAvatarURL,
            thumbnailURL: old.thumbnailURL.isEmpty ? new.thumbnailURL : old.thumbnailURL,
            viewCount: new.viewCount ?? old.viewCount,
            publishedAt: new.publishedAt ?? old.publishedAt,
            duration: old.duration ?? new.duration,
            isLive: new.isLive,
            isShort: old.isShort || new.isShort
        ).strippedForLocalStorage
    }

    // MARK: - Reading

    func fraction(forVideoId videoId: String) -> Double? {
        lock.lock()
        defer { lock.unlock() }
        return fractions[videoId]
    }

    // MARK: - Writing

    /// Moves `video` to the top of the history, adding it if it is new.
    /// Called once per playback start.
    func recordWatch(_ video: Video) {
        guard HistorySettings.savesOnDevice, !video.id.isEmpty else {
            return
        }
        lock.lock()
        var entry = LocalHistoryEntry(
            video: video.strippedForLocalStorage,
            watchedAt: Date(),
            fraction: nil
        )
        if let index = entries.firstIndex(where: { $0.video.id == video.id }) {
            let old = entries.remove(at: index)
            entry.video = Self.merged(old.video, with: video)
            entry.fraction = old.fraction
        }
        entries.insert(entry, at: 0)
        while entries.count > Self.maxEntries {
            let dropped = entries.removeLast()
            fractions.removeValue(forKey: dropped.video.id)
        }
        lock.unlock()
        didChange()
    }

    /// Fills the gaps of a row already in the history. Never adds one, so a
    /// watch page loaded with history paused stays out of it.
    func updateMetadata(_ video: Video) {
        lock.lock()
        guard let index = entries.firstIndex(where: { $0.video.id == video.id }) else {
            lock.unlock()
            return
        }
        entries[index].video = Self.merged(entries[index].video, with: video)
        lock.unlock()
        didChange()
    }

    /// No notification: cells read progress when they are configured, and a
    /// tick every 15s would reload the History list under the user's finger.
    func updateProgress(videoId: String, fraction: Double) {
        lock.lock()
        guard let index = entries.firstIndex(where: { $0.video.id == videoId }) else {
            lock.unlock()
            return
        }
        entries[index].fraction = fraction
        fractions[videoId] = fraction
        lock.unlock()
        schedulePersist()
    }

    func remove(videoId: String) {
        lock.lock()
        entries.removeAll { $0.video.id == videoId }
        fractions.removeValue(forKey: videoId)
        lock.unlock()
        didChange()
    }

    func removeAll() {
        lock.lock()
        entries.removeAll()
        fractions.removeAll()
        lock.unlock()
        didChange()
    }

    // MARK: - Persistence

    private func didChange() {
        schedulePersist()
        let post = {
            NotificationCenter.default.post(
                name: Self.didChangeNotification,
                object: self
            )
        }
        if Thread.isMainThread {
            post()
        } else {
            DispatchQueue.main.async(execute: post)
        }
    }

    private func schedulePersist() {
        persistQueue.async {
            guard self.pendingWrite == nil else {
                return
            }
            // Strong on purpose: the store lives for the whole app, and
            // `pendingWrite` is cleared as soon as the write runs.
            let work = DispatchWorkItem {
                self.pendingWrite = nil
                self.writeToDisk()
            }
            self.pendingWrite = work
            self.persistQueue.asyncAfter(
                deadline: .now() + Self.writeDelay,
                execute: work
            )
        }
    }

    /// Must run on `persistQueue`.
    private func writeToDisk() {
        lock.lock()
        let snapshot = entries
        lock.unlock()
        do {
            let data = try JSONEncoder().encode(snapshot)
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: fileURL, options: .atomic)
        } catch {
            AppLog.log("LocalHistory", "write failed: \(error)")
        }
    }

    @objc
    private func appDidEnterBackground() {
        // Synchronous: the app can be suspended as soon as this returns.
        persistQueue.sync {
            guard let work = self.pendingWrite else {
                return
            }
            work.cancel()
            self.pendingWrite = nil
            self.writeToDisk()
        }
    }
}
