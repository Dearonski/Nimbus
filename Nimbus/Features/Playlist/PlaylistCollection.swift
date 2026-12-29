import SwiftUI

struct PlaylistCollection: View {
    let section: LibrarySection
    let model: AppModel

    @Environment(\.metrics) private var metrics

    private var library: LibraryStore { model.library }
    private var controls: CollectionControls { model.collectionControls(for: section) }

    private var playlists: [SCPlaylist] {
        switch section {
        case .albums: library.albums
        case .stations: library.stations
        default: library.userPlaylists
        }
    }

    private struct Entry: Identifiable {
        let playlist: SCPlaylist
        let origin: CollectionOrigin
        var id: String { playlist.id }
    }

    private var entries: [Entry] { playlists.map { Entry(playlist: $0, origin: library.origin(of: $0)) } }

    private func matches(_ entry: Entry, _ scope: CollectionScope) -> Bool {
        switch scope {
        case .all: true
        case .created: entry.origin == .created
        case .liked: entry.origin != .created
        case .artist: entry.playlist.playlistType == "ARTIST_STATION"
        case .track: entry.playlist.playlistType == "TRACK_STATION"
        }
    }

    private func shown(_ all: [Entry]) -> [Entry] {
        let needle = controls.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matched = all.filter { entry in
            matches(entry, controls.scope) && (needle.isEmpty
                || entry.playlist.title.lowercased().contains(needle)
                || (entry.playlist.user?.username.lowercased().contains(needle) ?? false))
        }
        switch controls.sort {
        case .recent:
            return matched
        case .title:
            return matched.sorted { $0.playlist.title.localizedStandardCompare($1.playlist.title) == .orderedAscending }
        case .updated:
            return matched.sorted { ($0.playlist.lastModified ?? "") > ($1.playlist.lastModified ?? "") }
        case .tracks:
            return matched.sorted { $0.playlist.trackCount > $1.playlist.trackCount }
        }
    }

    private var phase: ListPhase { ListPhase(library.playlistList, isEmpty: playlists.isEmpty) }

    var body: some View {
        let all = entries
        let rows = shown(all)
        content(all: all, rows: rows)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task { library.loadPlaylistsIfNeeded() }
    }

    @ViewBuilder
    private func content(all: [Entry], rows: [Entry]) -> some View {
        switch phase {
        case .failed(let error):
            LoadFailure(title: "Couldn't load your library", message: error) { library.loadPlaylistsIfNeeded(force: true) }
        case .loading, .empty, .rows:
            if rows.isEmpty, phase != .loading {
                emptyState(all: all)
            } else if controls.layout == .grid {
                grid(all: all, rows: rows)
            } else {
                list(all: all, rows: rows)
            }
        }
    }

    private func grid(all: [Entry], rows: [Entry]) -> some View {
        CardCollection(items: rows,
                       rows: .grid(CardGrid(minimum: metrics.card, spacing: 18), token: metrics.card),
                       insets: NSEdgeInsets(top: 16, left: gutter, bottom: 16, right: gutter),
                       spacing: 22,
                       bottomReserve: PlayerPill.reservedHeight,
                       topToken: listToken,
                       paging: ListPaging(isLoading: false)
                           .standingIn(.grid(fillsColumn: true, metrics: metrics), while: phase == .loading),
                       chrome: CardCollectionChrome(header: AnyView(header(all: all, rows: rows))),
                       onClick: ShellSearchField.endEditing,
                       onPrefetch: { ArtworkPrefetcher.warm($0.map(\.playlist.coverURL), size: .hero) }) { entry in
            CollectionCard(playlist: entry.playlist, origin: entry.origin, model: model)
        }
        .ignoresSafeArea()
    }

    private func list(all: [Entry], rows: [Entry]) -> some View {
        CardCollection(items: rows,
                       rows: .measured(by: { _ in 0 }),
                       insets: NSEdgeInsets(top: 16, left: gutter, bottom: 16, right: gutter),
                       spacing: 2,
                       bottomReserve: PlayerPill.reservedHeight,
                       topToken: listToken,
                       paging: ListPaging(isLoading: false).standingIn(.collections(), while: phase == .loading),
                       chrome: CardCollectionChrome(header: AnyView(header(all: all, rows: rows))),
                       rowOutset: CollectionRow.inset,
                       onClick: ShellSearchField.endEditing,
                       onPrefetch: { ArtworkPrefetcher.warm($0.map(\.playlist.coverURL), size: .thumb) }) { entry in
            CollectionRow(playlist: entry.playlist, origin: entry.origin, model: model)
        }
        .ignoresSafeArea()
    }

    private var listToken: String { controls.query + "|" + controls.sort.rawValue + "|" + controls.scope.rawValue }

    private func header(all: [Entry], rows: [Entry]) -> some View {
        HStack(spacing: 12) {
            ScopeTabs(controls: controls)
                .padding(.leading, -10)
            Spacer(minLength: 0)
            Text(summary(all: all, rows: rows))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, gutter)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    private func summary(all: [Entry], rows: [Entry]) -> String {
        if phase == .loading { return "" }
        let noun = section.rawValue.lowercased()
        let singular = String(noun.dropLast())
        func count(_ n: Int) -> String { "\(n.formatted()) \(n == 1 ? singular : noun)" }
        if !controls.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(rows.count.formatted()) matching"
        }
        guard controls.scope == .all else { return count(rows.count) }
        let parts = controls.scopes.dropFirst().compactMap { scope -> String? in
            let n = all.filter { matches($0, scope) }.count
            return n > 0 ? "\(n.formatted()) \(scope.rawValue.lowercased())" : nil
        }
        return ([count(all.count)] + (parts.count > 1 ? [parts.joined(separator: ", ")] : [])).joined(separator: " · ")
    }

    private func emptyState(all: [Entry]) -> some View {
        let filtered = !controls.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let title: String
        let message: String
        if filtered {
            title = "Nothing matches"
            message = "No match in your \(all.count) \(section.rawValue.lowercased())."
        } else if controls.scope != .all, !all.isEmpty {
            title = "No \(controls.scope.rawValue.lowercased()) \(section.rawValue.lowercased())"
            message = scopeMessage
        } else {
            title = "No \(section.rawValue.lowercased())"
            message = emptyMessage
        }
        return VStack(spacing: 0) {
            if !all.isEmpty {
                HStack {
                    ScopeTabs(controls: controls).padding(.leading, -10)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, gutter)
                .padding(.top, 26)
            }
            ContentUnavailableView(title, systemImage: section.systemImage, description: Text(message))
                .frame(maxHeight: .infinity)
        }
    }

    private var scopeMessage: String {
        switch controls.scope {
        case .created: "Playlists you make show up here."
        case .liked: "\(section.rawValue) you like on SoundCloud show up here."
        default: "Stations of this kind you save show up here."
        }
    }

    private var emptyMessage: String {
        switch section {
        case .albums: "Albums you like or repost appear here."
        case .stations: "SoundCloud's stations you save appear here."
        default: "Playlists you create, like or repost appear here."
        }
    }
}
