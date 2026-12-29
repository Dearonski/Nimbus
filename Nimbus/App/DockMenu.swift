import AppKit

@MainActor
enum DockMenu {
    // AppKit asks again on every right click, so the menu is a snapshot and never needs updating.
    static func make(model: AppModel, showTrack: @escaping () -> Void) -> NSMenu? {
        guard model.isAuthenticated else { return nil }
        let player = model.player
        let library = model.library
        let menu = NSMenu()
        menu.autoenablesItems = false

        if let track = player.currentTrack {
            menu.addItem(NSMenuItem.running("\(track.title) — \(track.artistLine)", action: showTrack))
            menu.addItem(.separator())
        }
        menu.addItem(NSMenuItem.running(player.isPlaying ? "Pause" : "Play", enabled: player.currentTrack != nil) {
            player.togglePlayPause()
        })
        menu.addItem(NSMenuItem.running("Next", enabled: player.canGoNext) { Task { await player.next() } })
        menu.addItem(NSMenuItem.running("Previous", enabled: player.canGoPrevious) { Task { await player.previous() } })
        if let track = player.currentTrack {
            menu.addItem(NSMenuItem.running(library.isLiked(track) ? "Unlike" : "Like") { library.toggleLike(track) })
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem.running("Shuffle", isOn: player.isShuffled) { player.toggleShuffle() })

        let modes: [(String, RepeatMode)] = [("Off", .off), ("All", .all), ("One", .one)]
        let repeatMenu = NSMenu()
        repeatMenu.autoenablesItems = false
        for (title, mode) in modes {
            repeatMenu.addItem(NSMenuItem.running(title, isOn: player.repeatMode == mode) { player.setRepeat(mode) })
        }
        let repeatItem = NSMenuItem(title: "Repeat", action: nil, keyEquivalent: "")
        repeatItem.submenu = repeatMenu
        menu.addItem(repeatItem)
        return menu
    }
}
