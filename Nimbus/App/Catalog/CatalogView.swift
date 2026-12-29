#if DEBUG
import AppKit
import SwiftUI

enum CatalogPage: Hashable, Identifiable {
    case foundation(Foundation)
    case component(Component)
    case screen(Screen)

    var id: Self { self }

    enum Foundation: String, CaseIterable {
        case colors = "Colors"
        case typography = "Typography"
        case shape = "Radii & Spacing"
        case motion = "Motion"
        case glass = "Glass"
        case metrics = "Layout Metrics"
        case symbols = "SF Symbols"
        case brand = "Brand"
    }

    enum Component: String, CaseIterable {
        case controls = "Controls"
        case feedback = "Loading & Errors"
        case artwork = "Artwork & Cards"
        case rows = "Rows"
        case blocks = "Page Blocks"
        case waveform = "Waveform"
        case player = "Player"
        case banners = "Banners & Popovers"
    }

    enum Screen: String, CaseIterable {
        case window = "Whole Window"
        case home = "Home"
        case feed = "Feed"
        case likes = "Likes — List"
        case likesGrid = "Likes — Grid"
        case history = "History"
        case playlists = "Playlists"
        case albums = "Albums"
        case stations = "Stations"
        case following = "Following"
        case profile = "My Profile"
        case searchBlank = "Search — Blank"
        case searchResults = "Search — Results"
        case artist = "Artist"
        case artistBare = "Artist Without Banner"
        case track = "Track"
        case album = "Album"
        case playlist = "Playlist"
        case mix = "System Mix"
        case ownPlaylist = "Own Private Playlist"
        case genre = "Genre Chart"
        case followers = "Artist Followers"
        case profileLikes = "Artist Likes"
        case fullPlayer = "Full-Screen Player"
        case queue = "Queue"
        case activity = "Activity"
        case newPlaylist = "New Playlist"
        case playlistEditor = "Playlist Editor"
        case editProfile = "Edit Profile"
        case welcome = "Sign In"
        case settings = "Settings"

        var takesVariant: Bool {
            ![.window, .fullPlayer, .queue, .newPlaylist, .welcome, .settings].contains(self)
        }
    }

    var title: String {
        switch self {
        case .foundation(let page): page.rawValue
        case .component(let page): page.rawValue
        case .screen(let page): page.rawValue
        }
    }

    var section: String {
        switch self {
        case .foundation: "Foundations"
        case .component: "Components"
        case .screen(let page): page.group.rawValue
        }
    }

    var systemImage: String {
        switch self {
        case .foundation(let page): page.systemImage
        case .component(let page): page.systemImage
        case .screen(let page): page.systemImage
        }
    }
}

extension CatalogPage.Foundation {
    var systemImage: String {
        switch self {
        case .colors: "paintpalette"
        case .typography: "textformat"
        case .shape: "ruler"
        case .motion: "timer"
        case .glass: "drop"
        case .metrics: "rectangle.split.3x1"
        case .symbols: "star.square.on.square"
        case .brand: "n.square"
        }
    }
}

extension CatalogPage.Component {
    var systemImage: String {
        switch self {
        case .controls: "slider.horizontal.3"
        case .feedback: "exclamationmark.triangle"
        case .artwork: "photo.on.rectangle"
        case .rows: "list.bullet"
        case .blocks: "rectangle.stack"
        case .waveform: "waveform"
        case .player: "play.rectangle"
        case .banners: "bubble.left"
        }
    }
}

extension CatalogPage.Screen {
    enum Group: String, CaseIterable {
        case windows = "Windows"
        case library = "Library"
        case search = "Search"
        case pages = "Pages"
        case player = "Player"
        case sheets = "Sheets & Popovers"
    }

    var group: Group {
        switch self {
        case .window, .welcome, .settings: .windows
        case .home, .feed, .likes, .likesGrid, .history, .playlists, .albums, .stations, .following, .profile: .library
        case .searchBlank, .searchResults: .search
        case .artist, .artistBare, .track, .album, .playlist, .mix, .ownPlaylist, .genre, .followers, .profileLikes:
            .pages
        case .fullPlayer, .queue: .player
        case .activity, .newPlaylist, .playlistEditor, .editProfile: .sheets
        }
    }

    var systemImage: String {
        switch self {
        case .window: "macwindow"
        case .welcome: "person.badge.key"
        case .settings: "gearshape"
        case .home: "house"
        case .feed: "newspaper"
        case .likes: "heart"
        case .likesGrid: "square.grid.2x2"
        case .history: "clock"
        case .playlists: "music.note.list"
        case .albums: "square.stack"
        case .stations: "dot.radiowaves.left.and.right"
        case .following: "person.2"
        case .profile, .artist: "person.crop.circle"
        case .artistBare: "person.crop.square"
        case .searchBlank: "magnifyingglass"
        case .searchResults: "text.magnifyingglass"
        case .track: "music.note"
        case .album: "opticaldisc"
        case .playlist: "music.note.list"
        case .mix: "sparkles"
        case .ownPlaylist: "lock"
        case .genre: "chart.bar"
        case .followers: "person.3"
        case .profileLikes: "heart.text.square"
        case .fullPlayer: "record.circle"
        case .queue: "list.number"
        case .activity: "bell"
        case .newPlaylist: "plus.rectangle.on.rectangle"
        case .playlistEditor: "pencil"
        case .editProfile: "person.text.rectangle"
        }
    }
}

enum CatalogAppearance: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: Self { self }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum CatalogWidth: String, CaseIterable, Identifiable {
    case window = "Fit"
    case compact = "868"
    case wide = "1188"

    var id: Self { self }

    var points: CGFloat? {
        switch self {
        case .window: nil
        case .compact: 868
        case .wide: 1188
        }
    }
}

@Observable
final class CatalogState {
    var page: CatalogPage? = .foundation(.colors)
    var variant: CatalogVariant = .data
    var width: CatalogWidth = .window
    var appearance: CatalogAppearance = .system {
        didSet { onAppearance(appearance) }
    }

    @ObservationIgnored var onAppearance: (CatalogAppearance) -> Void = { _ in }
    @ObservationIgnored private(set) lazy var models = CatalogModels()

    func open(_ object: AnyHashable) {
        let data = CatalogData.shared
        switch object {
        case let track as SCTrack where track.id == data.tracks[0].id: page = .screen(.track)
        case let playlist as SCPlaylist:
            switch playlist.id {
            case data.album.id: page = .screen(.album)
            case data.mix.id: page = .screen(.mix)
            case data.ownPrivate.id: page = .screen(.ownPlaylist)
            default: page = .screen(.playlist)
            }
        case let user as SCUser: page = .screen(user.id == data.artists[7].id ? .artistBare : .artist)
        case is SCGenre: page = .screen(.genre)
        case let list as ProfileList:
            if case .likes = list { page = .screen(.profileLikes) } else { page = .screen(.followers) }
        case let section as LibrarySection:
            let screen: Screen? = switch section {
            case .home: .home
            case .feed: .feed
            case .likes: .likes
            case .history: .history
            case .playlists: .playlists
            case .albums: .albums
            case .stations: .stations
            case .following: .following
            case .profile: .profile
            case .search: .searchResults
            }
            page = screen.map { .screen($0) }
        default: NSSound.beep()
        }
    }

    typealias Screen = CatalogPage.Screen
}

struct CatalogView: View {
    @Bindable var state: CatalogState
    @State private var filter = ""
    @State private var collapsed: Set<String> = []

    var body: some View {
        NavigationSplitView {
            List(selection: $state.page) {
                sidebarSection("Foundations", CatalogPage.Foundation.allCases.map(CatalogPage.foundation))
                sidebarSection("Components", CatalogPage.Component.allCases.map(CatalogPage.component))
                ForEach(CatalogPage.Screen.Group.allCases, id: \.self) { group in
                    sidebarSection(group.rawValue, CatalogPage.Screen.allCases.filter { $0.group == group }.map(CatalogPage.screen))
                }
            }
            .searchable(text: $filter, placement: .sidebar, prompt: "Filter")
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            detail
                .navigationTitle(state.page?.title ?? "Catalog")
                .navigationSubtitle("\(state.page.map { "\($0.section) · " } ?? "")Nimbus UI kit · \(CatalogInventory.stamp)")
        }
        .toolbar {
            ToolbarItem {
                Picker("Data", selection: $state.variant) {
                    ForEach(CatalogVariant.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(!showsScreenControls)
            }
            ToolbarItem {
                Picker("Width", selection: $state.width) {
                    ForEach(CatalogWidth.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(!isScreen)
            }
            ToolbarItem {
                Picker("Appearance", selection: $state.appearance) {
                    ForEach(CatalogAppearance.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
        .task { CatalogArt.prepare() }
    }

    @ViewBuilder
    private func sidebarSection(_ title: String, _ pages: [CatalogPage]) -> some View {
        let shown = filter.isEmpty ? pages : pages.filter { $0.title.localizedCaseInsensitiveContains(filter) }
        if !shown.isEmpty {
            Section(title, isExpanded: expansion(of: title)) {
                ForEach(shown) { Label($0.title, systemImage: $0.systemImage).tag($0) }
            }
        }
    }

    private func expansion(of title: String) -> Binding<Bool> {
        Binding {
            !filter.isEmpty || !collapsed.contains(title)
        } set: { expanded in
            if expanded { collapsed.remove(title) } else { collapsed.insert(title) }
        }
    }

    private var isScreen: Bool {
        if case .screen = state.page { true } else { false }
    }

    private var showsScreenControls: Bool {
        if case .screen(let screen) = state.page { screen.takesVariant } else { false }
    }

    @ViewBuilder
    private var detail: some View {
        let shell = state.models.shells[state.variant]!
        Group {
            switch state.page {
            case .foundation(let page): CatalogFoundations(page: page)
            case .component(let page): CatalogComponents(page: page, model: state.models.data)
            case .screen(let screen): CatalogScreenHost(state: state, screen: screen)
            case nil: ContentUnavailableView("Choose a Section", systemImage: "square.grid.2x2")
            }
        }
        .environment(\.navigator, Navigator { [weak state] in state?.open(AnyHashable($0)) })
        .environment(shell.viewer)
        .environment(shell.room)
        .environment(state.models.model(isScreen ? state.variant : .data).library)
        .tint(.scOrange)
    }
}

struct CatalogSheet<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.largeTitle.bold())
                    if let subtitle {
                        Text(subtitle).font(.callout).foregroundStyle(.secondary)
                    }
                }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(28)
        }
        .adaptiveMetrics()
    }
}

struct Specimen<Content: View>: View {
    let name: String
    var file: String?
    var note: String?
    var usageKey: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(name).font(.system(.headline, design: .monospaced))
                    if let file {
                        Text(file).font(.caption).foregroundStyle(.tertiary)
                    }
                }
                if let note {
                    Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                UsageLine(surfaces: CatalogInventory.surfaces[usageKey ?? name])
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct UsageLine: View {
    let surfaces: [String]?

    var body: some View {
        if let surfaces {
            let screens = surfaces.filter { $0 != "kit" }
            Text(screens.isEmpty ? "Unused" : "Screens: " + screens.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(screens.isEmpty ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct StateCaption<Content: View>: View {
    let text: String
    @ViewBuilder let content: Content

    init(_ text: String, @ViewBuilder content: () -> Content) {
        self.text = text
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            content
        }
    }
}

struct FlowRow<Content: View>: View {
    var spacing: CGFloat = 20
    @ViewBuilder let content: Content

    var body: some View {
        CatalogFlow(spacing: spacing) { content }
    }
}

nonisolated struct CatalogFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max($0.count - 1, 0)) }.max() ?? 0
        let height = rows.map { $0.map(\.size.height).max() ?? 0 }.reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: min(width, proposal.width ?? width), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            let height = row.map(\.size.height).max() ?? 0
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += height + spacing
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var x: CGFloat = 0
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                rows.append([])
                x = 0
            }
            rows[rows.count - 1].append((index, size))
            x += size.width + spacing
        }
        return rows
    }
}
#endif
