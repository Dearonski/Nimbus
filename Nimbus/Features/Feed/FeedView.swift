import SwiftUI

/// The social half of SoundCloud, given its own destination instead of being buried at the
/// bottom of Home: posts and reposts from the people you follow.
struct FeedView: View {
    let model: AppModel

    @Environment(\.metrics) private var metrics

    var body: some View {
        let feed = model.library.stream
        let items = feed.items
        let tracks: [SCTrack] = items.compactMap {
            if case .track(let t) = $0.content { t } else { nil }
        }
        let queue = PlayQueue.exactly(tracks)
        // Cards, not rows: they carry their own edges, so the feed spaces them out and drops
        // the dividers that used to separate compact lines.
        let phase = ListPhase(feed, isEmpty: items.isEmpty)
        return CardCollection(items: items,
                              rows: .measured(by: StreamItemView.heightVariant(of:), token: metrics.listArtwork),
                              insets: NSEdgeInsets(top: 12, left: gutter, bottom: 12, right: gutter),
                              spacing: 20,
                              bottomReserve: PlayerPill.reservedHeight,
                              paging: ListPaging(feed, padding: 20)
                                  .standingIn(.posts(outset: 4, metrics: metrics), while: phase == .loading),
                              onPrefetch: StreamItemView.warm) { item in
            StreamItemView(item: item, model: model, queue: queue)
        }
        .ignoresSafeArea()
        .listStatus(phase, failure: "Couldn't load your feed",
                    retry: { model.library.reloadStream() }) {
            ContentUnavailableView("Nothing here yet", systemImage: "newspaper",
                description: Text("Follow some artists and their posts show up here."))
        }
        .task { model.library.loadStreamIfNeeded() }
    }
}
