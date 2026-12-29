import SwiftUI

/// Mirrors SoundCloud's own navigation: discovery and the social feed are separate destinations,
/// and the library splits the things `/me/library/all` already distinguishes.
enum LibrarySection: String, CaseIterable, Identifiable {
    case search = "Search"
    case home = "Home"
    case feed = "Feed"
    case likes = "Likes"
    case playlists = "Playlists"
    case albums = "Albums"
    case stations = "Stations"
    case following = "Following"
    case history = "History"
    case profile = "Profile"

    var id: String { rawValue }
    var systemImage: String {
        switch self {
        case .search: "magnifyingglass"
        case .home: "house"
        case .feed: "newspaper"
        case .likes: "heart"
        case .playlists: "music.note.list"
        case .albums: "square.stack"
        case .stations: "dot.radiowaves.left.and.right"
        case .following: "person.2"
        case .history: "clock"
        case .profile: "person.crop.circle"
        }
    }

    static var browseCases: [LibrarySection] { [.home, .feed] }
    static var libraryCases: [LibrarySection] { [.likes, .playlists, .albums, .stations, .following, .history] }

    static let storageKey = "librarySection"
}

/// A plain stack rather than a List: `.listStyle(.sidebar)` layers its own horizontal insets on top
/// of the row's, so the highlight never lines up with the column edges. Nine fixed destinations
/// need none of what List provides.
struct SidebarNav: View {
    @Binding var section: LibrarySection?
    /// Lit only while the column shows the section's own page, as Finder lights a location only
    /// while you are in it: a track opened from Likes is no longer Likes.
    var highlighted: LibrarySection?
    var onSelect: (LibrarySection) -> Void = { _ in }
    var onDrop: (SCTrack, LibrarySection) -> Void = { _, _ in }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(LibrarySection.browseCases) { item in
                    SidebarRow(item: item, selection: $section, highlighted: highlighted, onSelect: onSelect)
                }

                Text("Library")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.top, 14)
                    .padding(.bottom, 2)

                ForEach(LibrarySection.libraryCases) { item in
                    SidebarRow(item: item, selection: $section, highlighted: highlighted, onSelect: onSelect)
                        .modifier(SidebarTrackDrop(item: item, onDrop: onDrop))
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)
        }
        .scrollContentBackground(.hidden)
    }
}

/// Rows draw their own selection: List's built-in highlight paints with the system accent colour
/// (blue by default), which no tint can override.
struct SidebarRow: View {
    let item: LibrarySection
    @Binding var selection: LibrarySection?
    var highlighted: LibrarySection?
    var onSelect: (LibrarySection) -> Void = { _ in }

    @State private var hovering = false

    private var isActive: Bool { highlighted == item }
    private var tint: AnyShapeStyle { isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary) }

    var body: some View {
        // Hand-built rather than a Label: Music sets the icon 18pt in from the pill edge and 10pt
        // clear of the title, and Label exposes neither gap. The fixed icon box also keeps titles
        // aligned, since the symbols differ in width.
        HStack(spacing: 10) {
            Image(systemName: item.systemImage)
                .font(.system(size: 15))
                .foregroundStyle(tint)
                .frame(width: 20)
            Text(item.rawValue)
                .foregroundStyle(tint)
            Spacer(minLength: 0)
        }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 7)
            .padding(.leading, 18)
            .padding(.trailing, 12)
            .background {
                // Music tints only the label and keeps the pill itself neutral grey; an accent-filled
                // row reads as a button rather than a selection.
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(isActive ? 0.075 : (hovering ? 0.04 : 0)))
            }
            .contentShape(Rectangle())
            .onTapGesture {
                onSelect(item)
                selection = item
            }
            .onHover { hovering = $0 }
    }
}

private struct SidebarTrackDrop: ViewModifier {
    let item: LibrarySection
    let onDrop: (SCTrack, LibrarySection) -> Void

    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.tint, lineWidth: 2)
                    .opacity(isTargeted ? 1 : 0)
            }
            .onDrop(of: item == .likes || item == .playlists ? [TrackDrag.type] : [], isTargeted: $isTargeted) {
                guard let track = TrackDrag.take($0) else { return false }
                onDrop(track, item)
                return true
            }
    }
}

struct AccountRow: View {
    let model: AppModel
    // A step in the history, as a sidebar row is: setting the section did nothing from a page already inside it.
    let onSelect: (LibrarySection) -> Void

    private var me: SCUser? { model.library.meUser }

    var body: some View {
        HStack(spacing: 8) {
            Artwork(me, size: .thumb, placeholderOpacity: 0.2)
                .frame(width: 26, height: 26)
                .clipShape(Circle())

            Text(me?.username ?? "Account")
                .font(.system(size: 13)).lineLimit(1)
                .foregroundStyle(.primary)

            Spacer()

            Menu {
                Button { onSelect(.profile) } label: {
                    Label("My Profile", systemImage: "person.crop.circle")
                }
                Divider()
                Button(role: .destructive) { model.signOut() } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

// The sidebar column's whole content, hosted on its own: the split view above it is AppKit's.
struct SidebarColumn: View {
    let model: AppModel
    @Bindable var shell: ShellState

    var body: some View {
        SidebarNav(section: $shell.section, highlighted: shell.shown as? LibrarySection, onSelect: shell.select,
                   onDrop: dropped)
            // Measured off App Store's sidebar field: 28 points tall, 8 below the titlebar, 18 above the first row.
            .safeAreaInset(edge: .top, spacing: 14) {
                SidebarSearch(model: model, shell: shell)
                    .controlSize(.large)
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 4) {
                    AccountRow(model: model, onSelect: shell.select)
                    Link("Powered by SoundCloud", destination: URL(string: "https://soundcloud.com")!)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
            }
            .task { model.library.loadMe() }
            .task { model.library.loadTrackStateIfNeeded() }
            .task { await model.restoreSession() }
    }

    private func dropped(_ track: SCTrack, on section: LibrarySection) {
        guard section == .playlists else {
            if !model.library.isLiked(track) { model.library.toggleLike(track) }
            return
        }
        // A menu runs its own event loop, and the drag has to end first.
        Task { PlaylistAdding.choose(for: track, in: model.library, player: model.player) }
    }
}

// Music's sidebar search: on every page, and typing in it is going to Search.
struct SidebarSearch: NSViewRepresentable {
    let model: AppModel
    let shell: ShellState

    func makeCoordinator() -> SidebarSearchCoordinator {
        SidebarSearchCoordinator(model: model, shell: shell)
    }

    func makeNSView(context: Context) -> ShellSearchField {
        context.coordinator.query.field
    }

    func updateNSView(_ field: ShellSearchField, context: Context) {
        context.coordinator.query.show(model.searchControls.query)
    }
}

@MainActor
final class SidebarSearchCoordinator {
    let query: QueryField
    private let controls: SearchControls
    private let suggestions: SearchSuggestions
    private var popup: SuggestionsPopup?

    init(model: AppModel, shell: ShellState) {
        let controls = model.searchControls
        let suggestions = SearchSuggestions(api: model.api)
        let field = SidebarSearchField()
        field.onClick = { shell.showSearch() }
        shell.searchField = field
        self.controls = controls
        self.suggestions = suggestions
        query = QueryField(field, placeholder: "Search", text: controls.query, onChange: { text in
            controls.query = text
            if !controls.isBlank { shell.showSearch() }
            suggestions.update(for: text)
        }, onSubmit: { _ in
            controls.submit()
            suggestions.clear()
        })
        query.onEndEditing = { suggestions.clear() }
        query.interceptCommand = { [weak self] in self?.handle($0) ?? false }
        popup = SuggestionsPopup(suggestions: suggestions, field: field) { [weak self] in self?.pick($0) }
    }

    private func pick(_ text: String) {
        suggestions.clear()
        query.show(text)
        controls.query = text
        controls.remember(text)
        query.field.window?.makeFirstResponder(nil)
    }

    private func handle(_ selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)) where !suggestions.items.isEmpty:
            suggestions.move(1)
        case #selector(NSResponder.moveUp(_:)) where !suggestions.items.isEmpty:
            suggestions.move(-1)
        case #selector(NSResponder.insertNewline(_:)):
            guard let current = suggestions.current else { return false }
            pick(current)
        case #selector(NSResponder.cancelOperation(_:)) where !suggestions.items.isEmpty:
            suggestions.clear()
        default:
            return false
        }
        return true
    }
}

final class SidebarSearchField: ShellSearchField {
    var onClick: () -> Void = {}
    private var focusAsked = false

    func focus() {
        focusAsked = true
        window?.makeFirstResponder(self)
        focusAsked = false
    }

    // A window picks its first text field itself when shown, and this one would take Space from playback.
    override var acceptsFirstResponder: Bool {
        focusAsked || [.leftMouseDown, .keyDown].contains(NSApp.currentEvent?.type)
    }

    override func mouseDown(with event: NSEvent) {
        onClick()
        super.mouseDown(with: event)
    }
}
