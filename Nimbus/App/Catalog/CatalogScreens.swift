#if DEBUG
import AppKit
import SwiftUI

struct CatalogScreenHost: View {
    let state: CatalogState
    let screen: CatalogPage.Screen

    var body: some View {
        let variant = screen.takesVariant ? state.variant : .data
        let shell = state.models.shells[variant]!
        let page = CatalogScreenGate(state: state, screen: screen, variant: variant)
            .environment(\.navigator, Navigator { [weak state] in state?.open(AnyHashable($0)) })
            .environment(state.models.model(variant).library)
            .environment(shell.viewer)
            .environment(shell.room)
            .tint(.scOrange)
            .background(.background)
        CatalogPageController(root: AnyView(page))
            .id("\(screen.rawValue)·\(variant.rawValue)")
            .frame(width: state.width.points)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea(.container, edges: .top)
    }
}

// Its own hosting controller, as in the shell: under the toolbar but beside the sidebar, which a split view's detail is not.
private struct CatalogPageController: NSViewControllerRepresentable {
    let root: AnyView

    func makeNSViewController(context: Context) -> NSHostingController<AnyView> {
        let controller = NSHostingController(rootView: root)
        controller.sizingOptions = []
        return controller
    }

    func updateNSViewController(_ controller: NSHostingController<AnyView>, context: Context) {
        controller.rootView = root
    }
}

// Seeds before the page is built, so the page finds its seeded model instead of making a fresh one that loads.
private struct CatalogScreenGate: View {
    let state: CatalogState
    let screen: CatalogPage.Screen
    let variant: CatalogVariant

    @State private var isReady = false

    var body: some View {
        Group {
            if isReady {
                CatalogScreen(state: state, screen: screen, variant: variant)
            } else {
                FaderLoader(size: 30)
            }
        }
        .task {
            let models = state.models
            models.preparePages(for: variant)
            switch screen {
            case .searchBlank: models.prepareSearch(variant, query: "")
            case .searchResults: models.prepareSearch(variant, query: "north")
            default: break
            }
            isReady = true
        }
    }
}

private struct CatalogScreen: View {
    let state: CatalogState
    let screen: CatalogPage.Screen
    let variant: CatalogVariant

    @State private var queueVisible = false
    @State private var section: LibrarySection? = .home

    private var model: AppModel { state.models.model(variant) }
    private var shell: ShellState { state.models.shells[variant]! }
    private var data: CatalogData { .shared }
    private var loadsNothing: Bool { variant == .loading || variant == .failure }

    var body: some View {
        content
            // In the app the split view measures the room; unmeasured, it reads 0 wide and every rail drops under the page.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                shell.room.shellWidth = width
                shell.room.detailMinX = screen == .window ? Self.sidebarWidth + 1 : 0
            }
    }

    private static let sidebarWidth: CGFloat = 220

    @ViewBuilder
    private var content: some View {
        switch screen {
        case .window: window
        case .home: page(LibrarySection.home)
        case .feed: page(LibrarySection.feed)
        case .likes: dressed(LikesView(model: model, previewLayout: .list))
        case .likesGrid: dressed(LikesView(model: model, previewLayout: .grid))
        case .history: page(LibrarySection.history)
        case .playlists: page(LibrarySection.playlists)
        case .albums: page(LibrarySection.albums)
        case .stations: page(LibrarySection.stations)
        case .following: page(LibrarySection.following)
        case .profile: page(LibrarySection.profile)
        case .searchBlank, .searchResults: page(LibrarySection.search)
        case .artist: page(data.artists[0])
        case .artistBare: page(data.artists[7])
        case .track: page(data.tracks[0])
        case .album: page(data.album)
        case .playlist: page(data.playlist)
        case .mix: page(data.mix)
        case .ownPlaylist: page(data.ownPrivate)
        case .genre: page(SCGenre.charts[4])
        case .followers: page(ProfileList.followers(data.artists[0]))
        case .profileLikes: page(ProfileList.likes(data.artists[0]))
        case .fullPlayer:
            FullPlayerView(model: model, onOpen: { state.open($0) }, startsOpen: true)
                .environment(FullPlayerPresenter.shownForPreview())
        case .queue:
            HStack(spacing: 0) {
                Divider()
                QueuePanel(player: model.player, onClose: {}).frame(width: 320)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        case .activity: card(ActivityPopover(store: model.library.activity))
        case .newPlaylist: card(NewPlaylistSheet(cover: data.tracks[0], close: {}, create: { _, _ in }))
        case .playlistEditor: card(playlistEditor)
        case .editProfile: card(EditProfileView(model: model, onSaved: {}, previewProfile: loadsNothing ? nil : editableProfile))
        case .welcome:
            // The real button opens SoundCloud's sign-in page, which the sandbox must not reach.
            card(WelcomeView(model: model)
                .frame(width: 560, height: 640)
                .overlay(alignment: .topLeading) { CatalogTrafficLights().padding(12) }
                .allowsHitTesting(false))
        case .settings: card(CatalogSettingsWindow(settings: SettingsView(model: model, updates: Updates(), showWindow: {})))
        }
    }

    // Sheets and popovers size themselves; a frame from outside only stretches or crops them.
    private func card(_ content: some View) -> some View {
        content
            .fixedSize()
            .background(.background.secondary)
            .clipShape(.rect(cornerRadius: 12))
            .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func page(_ object: AnyHashable) -> some View {
        dressed(ShellPages(model: model, shell: shell).content(for: object))
    }

    // What `ShellPages.dressed` gives a page, minus the reload triggers and the toolbar, plus the real pill on top.
    private func dressed(_ page: some View) -> some View {
        page
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: PlayerPill.reservedHeight) }
            .adaptiveMetrics()
            .environment(model.library)
            .environment(shell.viewer)
            .environment(shell.room)
            .coordinateSpace(.named(ShellPages.space))
            .overlay(alignment: .bottom) {
                PlayerPill(player: model.player, onOpenTrack: { state.open($0) }, onOpenArtist: { state.open($0) },
                           isQueueVisible: $queueVisible)
            }
    }

    private var window: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                SidebarNav(section: $section, highlighted: section)
                AccountRow(model: model, onSelect: { section = $0 })
            }
            .frame(width: Self.sidebarWidth)
            .background(.background.secondary)
            Divider()
            ShellPages(model: model, shell: shell).content(for: section ?? .home)
                .id(section)
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: PlayerPill.reservedHeight) }
                .adaptiveMetrics()
                .environment(model.library)
                .environment(shell.viewer)
                .environment(shell.room)
                .coordinateSpace(.named(ShellPages.space))
                .overlay(alignment: .bottom) {
                    PlayerPill(player: model.player, onOpenTrack: { state.open($0) }, onOpenArtist: { state.open($0) },
                               isQueueVisible: $queueVisible)
                }
            if queueVisible {
                Divider()
                QueuePanel(player: model.player, onClose: { queueVisible = false })
                    .frame(width: 320)
            }
        }
        .animation(.snappy, value: queueVisible)
    }

    private var playlistEditor: some View {
        let playlist = data.ownPrivate
        let page = model.pages.model(for: .playlist(playlist.id)) {
            let page = PlaylistPageModel(playlist: playlist, api: model.api, library: model.library)
            page.seedForPreview(tracks: playlist.hydratedTracks, likers: [], reposters: [], author: playlist.user)
            return page
        }
        return PlaylistEditor(page: page, library: model.library)
    }

    private var editableProfile: SCEditableProfile {
        let me = data.me
        var json: Fixture.JSON = ["username": me.username, "permalink": "demo-listener", "country_code": "RU"]
        json["first_name"] = "Demo"
        json["last_name"] = "Listener"
        json["city"] = me.city
        json["description"] = me.description
        json["avatar_url"] = me.avatarURL
        return Fixture.decode(json)
    }
}

#endif

// A TabView outside the Settings scene draws the old boxed tabs, so the window's toolbar tabs are drawn here.
private struct CatalogSettingsWindow: View {
    let settings: SettingsView
    @State private var tab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Text(tab.title)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .leading) { CatalogTrafficLights() }
                HStack(spacing: 2) {
                    ForEach(SettingsTab.allCases) { item in
                        Button { tab = item } label: {
                            VStack(spacing: 3) {
                                Image(systemName: item.systemImage).font(.system(size: 18)).frame(height: 22)
                                Text(item.title).font(.caption)
                            }
                            .foregroundStyle(item == tab ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                            .frame(minWidth: 64)
                            .padding(.vertical, 5)
                            .background(.quaternary.opacity(item == tab ? 1 : 0), in: .rect(cornerRadius: 7))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)
            Divider()
            settings.pane(tab)
        }
        .frame(width: SettingsView.width)
    }
}

private struct CatalogTrafficLights: View {
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { _ in Circle().fill(.quaternary).frame(width: 12, height: 12) }
        }
    }
}
