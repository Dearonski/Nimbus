# Nimbus

A native SoundCloud client for macOS — built in SwiftUI and AppKit, shaped like a Mac app
rather than a web page in a window.

https://github.com/user-attachments/assets/454ecfab-f74f-4e16-bb6b-24c675c85102

```
brew install --cask dearonski/tap/nimbus
```

macOS 26 or later, Apple Silicon. [Other ways to install](#installing).

## What it does

- **A record turning out of its sleeve.** ⇧⌘F opens the track full screen: the cover flies out of
  the player into its sleeve, the record slides out and spins at 33⅓ — faster or slower with the
  playback speed — and the comments surface over the title as the track reaches them. Grab the
  record and turn it to scratch through the track. Behind it, the cover's own colours drift
  slowly and change with the track.
- **Playback speed with a Vinyl mode.** From 0.5× to 2×, keeping the pitch or letting it ride
  with the tempo, the way sped-up and slowed edits sound.
- **Plays without the gap.** Two decks with the next track warmed up ahead of time, so a change of
  track lands in tens of milliseconds instead of a second and a half.
- **Drag tracks anywhere** — from any list into the queue at the spot you choose, onto Likes, into a
  playlist, or into another app as a link.
- **Play on Chromecast and AirPlay.** A Chromecast streams the track itself through SoundCloud's
  own receiver, while Nimbus keeps the queue, the volume and the speed.
- **The waveform, with its comments** — faces sit on the second they were written at, the way the
  site draws them.
- **Comments, likes, reposts and follows** — reading and writing, not a read-only viewer. What you
  play lands in your SoundCloud history, as it does from the website.
- **Your own playlists** — create, edit, reorder by drag and delete them, and add any track from
  its menu.
- **A library you can sort through** — playlists, albums and stations as a grid or a list, sorted and
  filtered; History by day, with the sets and artists you last played from on top.
- **Activity** — who followed you and who liked, reposted or commented on your uploads, behind a
  bell in the toolbar, with Follow Back on a new follower and an optional banner.
- **Moves like a Mac app.** Back and forward with a swipe, the way Finder does; lists that stay
  smooth however far you scroll and load more before you reach the end; menus laid out as Music's,
  with the shortcuts to match.
- **Stays current and picks up where you left off.** Feeds, likes and history refresh on their
  own; the queue, the track and the page you were on come back after a restart, and a page you
  open again comes back instantly instead of loading over.
- **SoundCloud links open in the app** — in descriptions, in a pasted search, `on.soundcloud.com`
  share links included — and from other apps through Services › Open in Nimbus.
- **Instant search** across everything you have already browsed, while SoundCloud's own results
  load in. With the field empty, each genre's trending playlist is there to browse.
- **Now Playing, the media keys and a Dock menu**, because it is a Mac app.

Go+ and region-locked tracks are marked and skipped, as they are on the site.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/home-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/home-light.png">
  <img alt="Nimbus — Home" src="assets/home-light.png">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/track-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/track-light.png">
  <img alt="A track page — the waveform with its comments" src="assets/track-light.png">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/likes-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/likes-light.png">
  <img alt="Likes as a grid, with the queue open" src="assets/likes-light.png">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/artist-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/artist-light.png">
  <img alt="An artist page" src="assets/artist-light.png">
</picture>

## Keyboard

| | |
|---|---|
| Play / Pause | Space |
| Next / Previous | ⌘→ / ⌘← |
| Volume | ⌘↑ / ⌘↓ |
| Full Screen Player | ⇧⌘F |
| Faster / Slower / Normal Speed | ⌥⌘] / ⌥⌘[ / ⌥⌘0 |
| Go to Current Track | ⌘L |
| Home, Feed, Likes… | ⌘1 – ⌘8 |
| Show Queue | ⌥⌘U |
| Back / Forward | ⌘[ / ⌘] |
| Find | ⌘F |
| New Playlist | ⌘N |
| Hide Sidebar | ⌃⌘S |
| Refresh | ⌘R |
| Shuffle | ⇧⌘S |

## Requirements

**macOS 26.0 or later, on Apple Silicon.** The interface is built on Liquid Glass, which arrived in
macOS 26; there is no fallback for earlier versions, and no Intel build.

## Installing

With [Homebrew](https://brew.sh):

```
brew install --cask dearonski/tap/nimbus
```

Or download `Nimbus-<version>.dmg` from [Releases](https://github.com/Dearonski/Nimbus/releases) and
drag Nimbus into Applications.

The build is signed, but not notarised by Apple, so the first launch needs one extra step:

1. Open Nimbus. macOS says it cannot check it for malicious software — click **Done**.
2. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to
   Nimbus, then confirm.

After that it opens like any other app, updates included. Sign in happens in a web view, the same
as on soundcloud.com.

Notarisation takes a paid Apple Developer ID, and the first donations go towards it — see
[Supporting Nimbus](#supporting-nimbus).

### Building from source

```
git clone https://github.com/Dearonski/Nimbus.git
cd Nimbus
open Nimbus.xcodeproj
```

Run the `Nimbus` scheme with your own Apple developer account (a free one is enough) selected in
the target's Signing & Capabilities. `tools/release.sh` builds the DMG.

## Reporting a problem

`Help → Report an Issue…` inside the app fills in the version, the system and a slice of the log
for you.

## Supporting Nimbus

Nimbus is free, with every feature for everyone, and stays that way. The first donations go towards
an Apple Developer ID ($99 a year), so that the build can be notarised and opens without the Open
Anyway step.

- [Boosty](https://boosty.to/dearonski) — by card; the page is in Russian.
- USDT on **TRC-20 (Tron)** only — `TM1WWaKMjkRoxpfNawVh8Grjb91qdQ25jG`
- Bitcoin — `bc1qaxehejtrvyd33h6yap4u0mtyn7axq2wvgwqs7n`

## Not affiliated with SoundCloud

Nimbus is an unofficial client, not connected with SoundCloud in any way. It talks to the same
internal API the website uses, with your own session, and it is meant for personal use. SoundCloud's
Terms of Service apply to you as a listener exactly as they do in the browser.

Powered by SoundCloud.

## Thanks

- [nuage-macos](https://github.com/lbrndnr/nuage-macos) — a SwiftUI SoundCloud client whose reading
  of the internal API saved a great deal of guessing.
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — where the approach to SoundCloud's rotating
  `client_id` comes from.

## License

MIT — see [LICENSE](LICENSE).
