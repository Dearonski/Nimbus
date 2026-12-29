import AppKit
import SwiftUI
import UserNotifications

// The one window, as in Music: the welcome screen until there is a session, then the shell.
@MainActor
final class MainWindowController: NSWindowController {
    private let model: AppModel
    private let toolbar = ShellToolbar()

    private struct Shell {
        let state: ShellState
        let split: ShellSplitController
        let keys: ShellKeys
        let triggers: RefreshTriggers
    }

    private var shell: Shell?
    private var activityPolling: Task<Void, Never>?
    private var activityPopover: NSPopover?
    private var waitingLink: URL?
    private var linkOpening: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = "Nimbus"
        window.toolbarStyle = .unified
        super.init(window: window)
        toolbar.register(LikesToolbar(controls: model.likesControls), for: .likes)
        toolbar.register(SearchToolbar(controls: model.searchControls), for: .search)
        toolbar.register(CollectionToolbar(controls: model.playlistsControls, items: .playlists) { [model] in
            createEmptyPlaylist(model)
        }, for: .playlists)
        toolbar.register(CollectionToolbar(controls: model.albumsControls, items: .albums), for: .albums)
        toolbar.register(CollectionToolbar(controls: model.stationsControls, items: .stations), for: .stations)
        toolbar.register(HistoryToolbar(controls: model.historyControls), for: .history)
        present()
        followSession()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    private func followSession() {
        withObservationTracking { _ = model.isAuthenticated } onChange: { [weak self] in
            Task { @MainActor in
                self?.present()
                self?.followSession()
            }
        }
    }

    private func present() {
        guard let window else { return }
        if model.isAuthenticated {
            guard shell == nil else { return }
            showShell(in: window)
        } else {
            showWelcome(in: window)
        }
    }

    // MARK: - Welcome

    private func showWelcome(in window: NSWindow) {
        if let shell {
            shell.split.tearDown()
            model.shell = nil
            self.shell = nil
        }
        activityPolling?.cancel()
        activityPolling = nil
        activityPopover?.close()
        // The toolbar is the window's, not the view's: left behind, the welcome screen kept Back and Forward.
        toolbar.detach()
        window.setFrameAutosaveName("")
        window.titlebarAppearsTransparent = true
        window.contentMinSize = NSSize(width: 560, height: 640)
        window.styleMask.remove(.resizable)
        window.title = "Nimbus"
        window.contentViewController = NSHostingController(rootView: WelcomeView(model: model)
            .frame(width: 560, height: 640)
            .tint(.scOrange))
        window.setContentSize(NSSize(width: 560, height: 640))
        window.center()
    }

    // MARK: - Shell

    private func showShell(in window: NSWindow) {
        let state = ShellState(model: model)
        let split = ShellSplitController(model: model, shell: state)
        let keys = ShellKeys(model: model, viewer: state.viewer, fullPlayer: state.fullPlayer) { [weak window] in
            window
        }
        let shell = Shell(state: state, split: split, keys: keys, triggers: RefreshTriggers(model: model))
        self.shell = shell
        model.shell = state
        state.focusToolbarField = { [weak toolbar] in toolbar?.focusField(on: $0) }

        window.styleMask.insert(.resizable)
        window.titlebarAppearsTransparent = false
        window.contentViewController = split
        // The columns' own minimums hold the rest: narrower than both, the sidebar folds away, as Mail's does.
        window.contentMinSize = NSSize(width: 580, height: 620)
        toolbar.attach(to: window)
        window.setContentSize(NSSize(width: 1200, height: 780))
        window.center()
        // Puts back the frame the window was left with, if there is one.
        window.setFrameAutosaveName("main")
        follow(state)
        restoreLastPage(state)
        toolbar.onActivity = { [weak self] item in self?.toggleActivity(from: item) }
        activityPolling = Task { [activity = model.library.activity] in await activity.keepFresh() }
        followActivity()
        if let waitingLink { open(waitingLink) }
    }

    // MARK: - Links

    // Signed out, the link waits for the shell that follows the sign-in.
    func open(_ link: URL) {
        guard let state = shell?.state else {
            waitingLink = link
            return
        }
        waitingLink = nil
        linkOpening?.cancel()
        let model = model
        linkOpening = Task { [weak state] in
            let item = await SoundCloudLink.resolve(link, api: model.api)
            guard !Task.isCancelled else { return }
            switch item {
            case .track(let track): state?.reveal(track)
            case .user(let user): state?.reveal(user)
            case .playlist(let playlist): state?.reveal(playlist)
            case nil: model.player.report("Couldn't open this link")
            }
        }
    }

    // The title and the toolbar's pair follow the history.
    private func follow(_ state: ShellState) {
        withObservationTracking {
            toolbar.show(page: state.shown)
            window?.title = state.title
            toolbar.update(canGoBack: state.canGoBack, canGoForward: state.canGoForward,
                           goBack: { [weak state] in state?.goBack() },
                           goForward: { [weak state] in state?.goForward() })
        } onChange: { [weak self, weak state] in
            Task { @MainActor in
                guard let self, let state, self.shell?.state === state else { return }
                self.follow(state)
            }
        }
    }

    private func followActivity() {
        withObservationTracking {
            toolbar.setActivity(count: model.library.activity.unseenCount)
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.shell != nil else { return }
                self.followActivity()
            }
        }
    }

    func showActivity() {
        guard activityPopover?.isShown != true else { return }
        toolbar.showActivity()
    }

    private func toggleActivity(from item: NSToolbarItem) {
        if let activityPopover, activityPopover.isShown {
            activityPopover.close()
            return
        }
        let popover = NSPopover()
        popover.behavior = .transient
        let content = ActivityPopover(store: model.library.activity)
            .environment(\.navigator, Navigator { [weak self, weak popover] in
                self?.shell?.state.open(AnyHashable($0))
                popover?.close()
            })
            .environment(model.library)
            .tint(.scOrange)
        let host = NSHostingController(rootView: content)
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.show(relativeTo: item)
        activityPopover = popover
    }

    // Opens the page the window was left on, unless the user has gone somewhere else meanwhile.
    private func restoreLastPage(_ state: ShellState) {
        guard !Preference.opensHome, let memory = PageMemory.stored() else { return }
        let api = model.api
        Task { [weak state] in
            let before = state?.shown
            guard let page = await memory.resolve(api: api), let state, state.shown == before else { return }
            state.open(page)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    let model = AppModel()
    private var main: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        NSApp.servicesProvider = self
        showMainWindow()
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        DockMenu.make(model: model) { [weak self] in
            guard let self, let track = model.player.currentTrack else { return }
            showMainWindow()
            NSApp.activate()
            model.shell?.reveal(track)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let link = urls.lazy.compactMap(SoundCloudLink.url(fromAppLink:)).first else { return }
        open(link)
    }

    // Named by `NSMessage` in Nimbus-Info.plist: the Services menu's "Open in Nimbus".
    @objc func openInNimbus(_ pasteboard: NSPasteboard, userData: String,
                            error: AutoreleasingUnsafeMutablePointer<NSString>) {
        let text = pasteboard.string(forType: .URL) ?? pasteboard.string(forType: .string) ?? ""
        guard let link = SoundCloudLink.url(in: text) else {
            error.pointee = "This isn't a SoundCloud link."
            return
        }
        open(link)
    }

    private func open(_ link: URL) {
        showMainWindow()
        NSApp.activate()
        main?.open(link)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        await MainActor.run {
            showMainWindow()
            main?.showActivity()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        Diagnostics.end()
    }

    func showMainWindow() {
        let main = main ?? MainWindowController(model: model)
        self.main = main
        main.showWindow(nil)
    }
}
