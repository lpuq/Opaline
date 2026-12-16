# Opaline (Local History)

A small fork of [Opaline](https://github.com/verback2308/Opaline) that keeps your watch history and your own playlists **on your device** instead of in your YouTube account. You can leave history paused on the account and still have a History tab, and you can make playlists with or without signing in.

## What's different

- **Library → History lists what you watched on this device.** That includes videos and Shorts, with progress bars. You don't need to be signed in. Swipe left on a row to remove it.
- **Nothing about your viewing is reported to YouTube.** Upstream Opaline records history by sending YouTube's "watchtime" pings from your signed-in session. This fork doesn't send them unless you turn that on. It also stops pulling your account history to sync progress bars, because that would overwrite the local progress.
- **Videos pick up where you left off**, signed in or out. Your position is saved every 2 seconds and again when you close the player or switch videos, and anything past the first 5 seconds resumes. Upstream only saved it while signed in, every 15 seconds, lost the last stretch on close, and only resumed after 3% of the video.
- **The new-upload dots on Subscriptions use the local history** to tell which videos you've already seen.
- **Settings → History** has three controls:
  - *Save Watch History*: pauses or resumes the local history.
  - *Clear Watch History*: wipes the local history.
  - *Send History to YouTube*: off by default. On gives you upstream's behaviour back.

The history is a JSON file in the app's Application Support folder (`LocalWatchHistory.json`). It survives app updates and is deleted with the app. It's capped at the newest 5,000 videos.

## Local playlists

- **Make playlists that live on the device.** They work signed in or signed out, and they're never sent to YouTube. Create one from Library → Playlists (**New local playlist**) or straight from any Save menu.
- **Gold means local.** Local playlists sit in a gold **On This Device** section above your YouTube playlists. They have a gold frame and a gold "On this device" line, and they show in gold at the top of every Save menu.
- **Save from anywhere.** The watch screen's Save button and every video's "…" → Save to playlist list your local playlists first, then your YouTube playlists if you're signed in. Tap a ticked playlist to take the video out again.
- **Sort orders:** Custom, Date added (newest or oldest), Title A–Z and Channel A–Z.
- **Custom order** adds a switch for where new videos go (**Top** or **Bottom**) and a **Reorder** button with drag handles.
- **Play all** and **Shuffle** play the playlist as a queue, so autoplay follows your order.
- Swipe a video to remove it, or use its "…" → Remove from…. Rename or delete a playlist from **•••**, or swipe it in the Library list.

Playlists are stored in `LocalPlaylists.json` next to the history, and like the history they're deleted with the app.

This build also fixes videos opened from a link while signed out showing no title. Upstream only read titles from the TV-style page, so the player, history and playlists all came up blank.

Note that playing a video still means asking YouTube for the stream. If you're signed in, that request comes from your account, as in any YouTube client. What this fork removes is the history and watch-time reporting.

## Saved YouTube playlists

- **Save a YouTube playlist to your library.** Use the "…" menu on a channel's Playlists tab, or **Save to Library** at the top of any YouTube playlist.
- **It's linked, not copied.** The videos load from YouTube each time, so the list follows whatever the playlist's owner does.
- **It's marked as YouTube's.** It sits with your local playlists but wears a red **▶ YouTube** emblem and shows whose playlist it is: "YouTube · by Blender · 15 videos".
- **Broken saves are fixed.** Older builds could file a playlist card inside a local playlist as if it were one video, which then couldn't play. Those entries are turned into saved YouTube playlists automatically.
- **It works signed out.** YouTube playlists now open without an account through the web client, and Play all queues them.

## Video Lists: cards or compact rows

Settings → Appearance → **Video Lists** switches each part of the app between the big cards and compact rows: a small thumbnail with the title, channel and views beside it, like NewPipe. Each of these has its own switch: Home, Subscriptions, Playlists, Recommendations, Channel Pages, Search Results, and History & Downloads.

## Install with SideStore

Add this source in SideStore (Sources → +), or open the Pages URL on your phone and tap **Add source to SideStore**:

```
https://<your-github-username>.github.io/Opaline/apps.json
```

The app has its own bundle ID (`io.github.<owner>.opaline-localhistory`), so it installs alongside upstream Opaline rather than replacing it. Your upstream sign-in and settings don't carry over. With a free Apple ID, keep in mind that SideStore counts the app and its share extension against your app ID limit.

## How releases work

`.github/workflows/fork-release.yml` runs on every push to `main`:

1. builds an unsigned IPA on a macOS runner (Xcode 16, so the iOS 12 target still builds),
2. publishes it as a GitHub release tagged `lh-<version>`,
3. regenerates the source from the published releases and deploys it to GitHub Pages.

Version numbers start at upstream's version and get a new patch number for each fork release, so SideStore always sees an update. You can run the workflow by hand from the Actions tab. Its *source only* switch redeploys the Pages site without building.

Upstream's own `build-release.yml` and `publish-source.yml` are limited to verback2308's repository, so they stay idle in the fork.

## Pulling in upstream updates

Use **Sync fork** on GitHub, or `git fetch upstream && git merge upstream/main`. The fork touches only a few upstream files, mostly one or two lines each:

`WatchtimeTracker.swift`, `PlaybackFacade(+Pipeline).swift`, `WatchProgressStore.swift`, `WatchProgressSyncService.swift`, `BackgroundRefreshService.swift`, `HistoryViewController(+Table).swift`, `SettingsViewController(+Pages).swift`, `WatchViewController+Playback/Content.swift`, `ShortsViewController+Player.swift`, `SubscriptionsViewController+NewContent.swift`, `PlaylistsViewController.swift`, `PlaylistCell.swift`, `VideoActionMenu+Playlist.swift`, `WatchViewController+Save.swift`, `PlayerMenuOverlay(+Row).swift`, `InnertubeClient+WatchParsing.swift`, `InnertubeClient.swift`, `VideosViewController(+Collection).swift`, `HomeViewController.swift`, `ChannelViewController(+Layout).swift`, `SubscriptionVideoCell(+Layout).swift`, `SubscriptionsViewController(+Rows).swift`, `SearchViewController(+Table).swift`, `DownloadsViewController(+Table).swift`, `PlaylistVideosViewController(+Table).swift`, `WatchViewController+Layout/LayoutUpdates/CollectionDelegates.swift`, `UserDefaultsKeys.swift`, `en.lproj/Localizable.strings`, `make_ipa.sh`, and the two upstream workflows.

Everything else is in new files: `LocalHistoryStore.swift`, `HistorySettings.swift`, `HistoryViewController+Local.swift`, `SettingsViewController+History.swift`, `LocalPlaylist.swift`, `LocalPlaylistStore.swift`, `LocalPlaylistStyle.swift`, `Video+LocalStorage.swift`, `VideoActionMenu+LocalPlaylists.swift`, `PlaylistCell+Local.swift`, `PlaylistsViewController+Local.swift`, the `LocalPlaylistViewController` files, `LocalPlaylistHeaderView.swift`, `InnertubeClient+WebPlaylist.swift`, `YouTubePlaylistHeaderView.swift`, `PlaylistVideosViewController+Header.swift`, `VideoActionMenu+YouTubePlaylists.swift`, `ListStyle.swift`, `ListStyleSettingsViewController.swift`, `SettingsViewController+ListStyle.swift`, `scripts/make_fork_source.py`, and `fork-release.yml`.
