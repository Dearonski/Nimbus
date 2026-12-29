import SwiftUI

// What you have played, newest first: the sets and artists you came back to, then the tracks by day.
struct HistoryView: View {
    let model: AppModel

    @Environment(\.metrics) private var metrics
    @State private var confirmsClear = false

    private var feed: TrackFeed { model.library.history }
    private var phase: ListPhase { ListPhase(feed, isEmpty: feed.tracks.isEmpty) }
    private var controls: HistoryControls { model.historyControls }
    private var query: String { controls.query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private enum Row: Identifiable {
        case day(String)
        case track(SCTrack, played: String?)

        var id: String {
            switch self {
            case .day(let title): "d" + title
            case .track(let track, _): "t\(track.id)"
            }
        }

        var isDay: Bool { if case .day = self { true } else { false } }
        var trackValue: SCTrack? { if case .track(let track, _) = self { track } else { nil } }

        var heightKey: AnyHashable {
            switch self {
            case .day: "day"
            case .track(let track, _): ["track", LikeCard.heightVariant(of: track)] as [AnyHashable]
            }
        }
    }

    private var tracks: [SCTrack] {
        let needle = query.lowercased()
        guard !needle.isEmpty else { return feed.tracks }
        return feed.tracks.filter {
            $0.title.lowercased().contains(needle) || $0.artistLine.lowercased().contains(needle)
        }
    }

    // Day headers only where the server said when; without it the list is one run, newest first.
    private func rows(_ tracks: [SCTrack]) -> [Row] {
        var rows: [Row] = []
        var day: String?
        var seen = Set<Int>()
        for track in tracks where seen.insert(track.id).inserted {
            let played = model.library.playedAt(track)
            if let played {
                let title = Self.dayTitle(played)
                if title != day {
                    rows.append(.day(title))
                    day = title
                }
            }
            rows.append(.track(track, played: played.map(Self.timeLabel)))
        }
        return rows
    }

    var body: some View {
        let shown = tracks
        content(shown)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                feed.loadIfNeeded()
                model.library.loadRecentContextsIfNeeded()
            }
            .confirmationDialog("Clear your listening history?", isPresented: $confirmsClear) {
                Button("Clear History", role: .destructive) { clear() }
            } message: {
                Text("This removes every track and set from your SoundCloud history, on all your devices.")
            }
    }

    @ViewBuilder
    private func content(_ shown: [SCTrack]) -> some View {
        switch phase {
        case .failed(let error):
            LoadFailure(title: "Couldn't load your history", message: error) {
                Task { await feed.loadMore() }
            }
        case .loading, .empty, .rows:
            if shown.isEmpty, phase != .loading {
                emptyState
            } else {
                list(shown)
            }
        }
    }

    private func list(_ shown: [SCTrack]) -> some View {
        let queue = feed.playQueue(shown, scoped: !query.isEmpty)
        let cards = controls.layout == .cards
        return CardCollection(items: rows(shown),
                              rows: .measured(by: { cards ? $0.heightKey : ($0.isDay ? "day" : "row") },
                                              token: metrics.listArtwork),
                              insets: NSEdgeInsets(top: 16, left: gutter, bottom: 16, right: gutter),
                              spacing: cards ? 20 : 2,
                              bottomReserve: PlayerPill.reservedHeight,
                              topToken: query + controls.layout.rawValue,
                              paging: ListPaging(feed)
                                  .standingIn(Self.placeholder(cards: cards, metrics: metrics), while: phase == .loading),
                              chrome: CardCollectionChrome(header: AnyView(header)),
                              rowOutset: cards ? 0 : TrackRow.inset,
                              onClick: ShellSearchField.endEditing,
                              onPrefetch: { rows in
                                  let tracks = rows.compactMap(\.trackValue)
                                  if cards { LikeCard.warm(tracks) } else {
                                      ArtworkPrefetcher.warm(tracks.map(\.coverURL), size: .thumb)
                                  }
                              }) { row in
            switch row {
            case .day(let title):
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, cards ? 0 : TrackRow.inset)
                    .padding(.top, 12)
                    .padding(.bottom, 2)
            case .track(let track, let played):
                if cards {
                    LikeCard(track: track, player: model.player, queue: queue)
                } else {
                    TrackRow(track: track, player: model.player, queue: queue, played: played)
                }
            }
        }
        .ignoresSafeArea()
        // Same rows keep their cells and heights, so a new layout gets a new list.
        .id(controls.layout)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 22) {
            if query.isEmpty {
                switch ListPhase(model.library.recentContextList, isEmpty: model.library.recentContexts.isEmpty) {
                case .rows: RecentContextsShelf(model: model)
                case .loading: ShelfSkeleton(title: RecentContextsShelf.title, titleSize: 17, spacing: 12)
                case .empty, .failed: EmptyView()
                }
            }

            if query.isEmpty {
                HStack {
                    SectionHeader(title: "Tracks", size: 17)
                    Spacer(minLength: 0)
                    Button { confirmsClear = true } label: {
                        Label("Clear History…", systemImage: "trash")
                    }
                    .glassButton()
                    .padding(.trailing, gutter)
                    .disabled(feed.tracks.isEmpty)
                }
            }
        }
        .padding(.top, 14)
    }

    // The first day's name stands over the rows, so its line is held too.
    private static func placeholder(cards: Bool, metrics: ContentMetrics) -> ListPlaceholder {
        let rows: ListPlaceholder = cards ? .posts(metrics: metrics) : .tracks(showsPlayed: true)
        let spacing: CGFloat = cards ? 20 : 2
        let line = 12 + SkeletonLine.lineHeight(11) + 2
        return ListPlaceholder(height: line + spacing + rows.height) {
            VStack(alignment: .leading, spacing: spacing) {
                SkeletonGroup { SkeletonLine(width: 52, textSize: 11) }
                    .padding(.horizontal, cards ? 0 : TrackRow.inset)
                    .padding(.top, 12)
                    .padding(.bottom, 2)
                rows.view
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            ContentUnavailableView(
                query.isEmpty ? "No history yet" : "Nothing matches",
                systemImage: "clock.arrow.circlepath",
                description: Text(query.isEmpty
                                  ? "Tracks you play here or in SoundCloud's apps show up here."
                                  : "No match in the \(feed.tracks.count) tracks loaded so far."))
            if !query.isEmpty {
                FeedFooter(isLoading: feed.isLoading, error: feed.nextPageError, retry: feed.loadMore)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func clear() {
        Task {
            do {
                try await model.library.clearHistory()
            } catch {
                model.player.report("Couldn't clear your history: \(error.surfaced())")
            }
        }
    }

    private static func dayTitle(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: .now)).day ?? 0
        if days < 7 { return date.formatted(.dateTime.weekday(.wide)) }
        if calendar.isDate(date, equalTo: .now, toGranularity: .year) {
            return date.formatted(.dateTime.day().month(.wide))
        }
        return date.formatted(.dateTime.day().month(.wide).year())
    }

    private static func timeLabel(_ date: Date) -> String {
        if Date.now.timeIntervalSince(date) < 3_600 * 6 {
            return date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
        }
        return date.formatted(date: .omitted, time: .shortened)
    }
}

// The sets, stations and artists you played from, the way the site leads its history.
struct RecentContextsShelf: View {
    static let title = "Recently Played"

    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: Self.title, size: 17)
            Shelf {
                ForEach(model.library.recentContexts) { context in
                    switch context {
                    case .playlist(let playlist): PlaylistCard(playlist: playlist, model: model)
                    case .artist(let user): ArtistCard(artist: user)
                    }
                }
            }
        }
    }
}

// An artist on a shelf of sets: the same size as the covers beside it, round.
struct ArtistCard: View {
    let artist: SCUser

    @Environment(\.metrics) private var metrics
    @State private var hovering = false

    var body: some View {
        NavButton(value: artist) {
            VStack(spacing: 8) {
                Artwork(artist, size: .mid)
                    .frame(width: metrics.card, height: metrics.card)
                    .clipShape(Circle())
                    .overlay { Circle().strokeBorder(.tint, lineWidth: 2).opacity(hovering ? 1 : 0) }
                VStack(spacing: 2) {
                    Text(artist.username).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Text("\(countString(artist.followersCount ?? 0)) followers")
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(width: metrics.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.15), value: hovering)
        .onScrollSafeHover { hovering = $0 }
    }
}
