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
            menu.addItem(item("\(track.title) — \(track.artistLine)", action: showTrack))
            menu.addItem(.separator())
        }
        menu.addItem(item(player.isPlaying ? "Pause" : "Play", enabled: player.currentTrack != nil) {
            player.togglePlayPause()
        })
        menu.addItem(item("Next", enabled: player.canGoNext) { Task { await player.next() } })
        menu.addItem(item("Previous", enabled: player.canGoPrevious) { Task { await player.previous() } })
        if let track = player.currentTrack {
            menu.addItem(item(library.isLiked(track) ? "Unlike" : "Like") { library.toggleLike(track) })
        }
        menu.addItem(.separator())
        menu.addItem(item("Shuffle", isOn: player.isShuffled) { player.toggleShuffle() })

        let modes: [(String, RepeatMode)] = [("Off", .off), ("All", .all), ("One", .one)]
        let repeatMenu = NSMenu()
        repeatMenu.autoenablesItems = false
        for (title, mode) in modes {
            repeatMenu.addItem(item(title, isOn: player.repeatMode == mode) { player.setRepeat(mode) })
        }
        let repeatItem = NSMenuItem(title: "Repeat", action: nil, keyEquivalent: "")
        repeatItem.submenu = repeatMenu
        menu.addItem(repeatItem)
        return menu
    }

    private static func item(_ title: String, enabled: Bool = true, isOn: Bool = false,
                             action run: @escaping () -> Void) -> NSMenuItem {
        let action = MenuAction(run)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.fire), keyEquivalent: "")
        item.target = action
        // The target is weak; this is what keeps it alive.
        item.representedObject = action
        item.isEnabled = enabled
        item.state = isOn ? .on : .off
        return item
    }
}

@MainActor
private final class MenuAction: NSObject {
    private let run: () -> Void

    init(_ run: @escaping () -> Void) { self.run = run }

    @objc func fire() { run() }
}
