#if DEBUG
import AppKit
import SwiftUI
import Testing
@testable import Nimbus

@MainActor
@Suite(.serialized)
struct SkeletonSizeTests {
    private static let models = CatalogModels()
    nonisolated private static let widths: [CGFloat] = [520, 912, 1300, 1700]

    private let data = CatalogData.shared
    private var model: AppModel { Self.models.data }
    private var track: SCTrack { data.tracks[1] }
    private var queue: PlayQueue { .exactly(data.tracks) }

    init() { CatalogArt.prepare() }

    private func height(_ view: some View, _ width: CGFloat, usable: CGFloat) -> CGFloat {
        let root = view
            .environment(\.metrics, ContentMetrics(usable: usable))
            .environment(model.library)
            .environment(\.navigator, Navigator { _ in })
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
        // Not `sizeThatFits(in:)`: under the test host it hands back the proposed height, and any two views match.
        return NSHostingView(rootView: root).fittingSize.height
    }

    private func expectMatch(_ name: String, live: CGFloat, skeleton: CGFloat, usable: CGFloat,
                             sourceLocation: SourceLocation = #_sourceLocation) {
        #expect((5..<5_000).contains(live), "\(name) was not laid out at \(usable): \(live)", sourceLocation: sourceLocation)
        // Avatars land on fractional sizes, so the two may round apart by less than a point.
        #expect(abs(live - skeleton) < 1, "\(name) at \(usable): live \(live), skeleton \(skeleton)",
                sourceLocation: sourceLocation)
    }

    private func expectMatch(_ name: String, _ live: some View, _ skeleton: some View, usable: CGFloat,
                             width: CGFloat? = nil, sourceLocation: SourceLocation = #_sourceLocation) {
        let width = width ?? usable
        expectMatch(name, live: height(live, width, usable: usable), skeleton: height(skeleton, width, usable: usable),
                    usable: usable, sourceLocation: sourceLocation)
    }

    @Test(arguments: [11, 11.5, 12, 12.5, 13, 14, 15, 17, 20, 24, 28] as [CGFloat])
    func textLine(size: CGFloat) {
        expectMatch("Text \(size)", live: height(Text("Agy").font(.system(size: size)), 300, usable: 912),
                    skeleton: SkeletonLine.lineHeight(size), usable: 912)
    }

    @Test(arguments: widths)
    func rows(usable: CGFloat) {
        let player = model.player
        let page = TrackPageModel(track: data.tracks[0], api: model.api)
        expectMatch("TrackRow", TrackRow(track: track, player: player, queue: queue, index: 1),
                    TrackRowsSkeleton(count: 1, indexWidth: 16), usable: usable)
        expectMatch("ChartRow", ChartRow(rank: 1, track: track, player: player, queue: queue),
                    ChartRowsSkeleton(count: 1), usable: usable)
        expectMatch("CollectionRow", CollectionRow(playlist: data.album, origin: .liked, model: model),
                    CollectionRowsSkeleton(count: 1), usable: usable)
        expectMatch("CommentRow", CommentRow(comment: data.comments[0], page: page, model: model),
                    CommentRowsSkeleton(count: 1), usable: usable)
        expectMatch("RecentPill", RecentPill(track: track, player: player, queue: queue),
                    PillGridSkeleton(count: 1, columns: [GridItem(.flexible())]), usable: usable, width: 280)
    }

    @Test(arguments: widths)
    func cards(usable: CGFloat) {
        let player = model.player
        let metrics = ContentMetrics(usable: usable)
        let circle = metrics.shelfAvatar + 24
        expectMatch("CollectionCard", CollectionCard(playlist: data.album, origin: .liked, model: model),
                    CardGridSkeleton(count: 1, fillsColumn: true), usable: usable, width: metrics.card)
        expectMatch("TrackCard", TrackCard(track: track, player: player, queue: queue),
                    CardGridSkeleton(count: 1), usable: usable, width: metrics.card)
        expectMatch("PlaylistCard", PlaylistCard(playlist: data.album, model: model),
                    CardGridSkeleton(count: 1), usable: usable, width: metrics.card)
        expectMatch("ArtistCircle", ArtistCircle(artist: data.artists[0]),
                    ArtistCirclesSkeleton(count: 1), usable: usable, width: circle)
        expectMatch("LikeCard", LikeCard(track: track, player: player, queue: queue),
                    LikeCardsSkeleton(count: 1), usable: usable)
        expectMatch("SetCard", SetCard(playlist: data.album, model: model),
                    SetCardsSkeleton(count: 1), usable: usable)
    }

    @Test(arguments: widths)
    func shelves(usable: CGFloat) {
        let shelf = ShelfData(id: "a", title: "More", subtitle: "Picked", playlists: [data.album])
        expectMatch("SelectionShelf", SelectionShelf(shelf: shelf, style: .square, model: model),
                    ShelfSkeleton(), usable: usable)
        expectMatch("SelectionShelf wide", SelectionShelf(shelf: shelf, style: .wide, model: model),
                    ShelfSkeleton(shape: .wide), usable: usable)
        expectMatch("ArtistShelf", ArtistShelf(artists: data.artists),
                    ShelfSkeleton(shape: .artists, title: "Artists"), usable: usable)
        expectMatch("RecentContextsShelf", RecentContextsShelf(model: model),
                    ShelfSkeleton(title: "Recently Played", titleSize: 17, spacing: 12), usable: usable)
        expectMatch("FeaturedMix", FeaturedMix(playlist: data.mix, eyebrow: "x", model: model),
                    FeaturedMix(playlist: nil, eyebrow: nil, model: model), usable: usable)
    }

    @Test func statTiles() {
        expectMatch("StatTiles", StatTiles.profile(data.me), StatTilesSkeleton(), usable: 912, width: 320)
    }

    // Rows vary with their text; the skeleton stands for the common two-line headline.
    @Test func activityRow() {
        let skeleton = height(ActivityRowsSkeleton(count: 1), 388, usable: 912)
        let rows = data.activities.map { height(ActivityRow(activity: $0, isNew: false), 388, usable: 912) }
        #expect(rows.contains { abs($0 - skeleton) < 1 }, "live \(rows), skeleton \(skeleton)")
    }

    // A list reserves this height before the skeleton is laid out, so the two must agree.
    @Test(arguments: widths)
    func reservedListHeights(usable: CGFloat) {
        let metrics = ContentMetrics(usable: usable)
        func check(_ name: String, _ skeleton: some View, reserved: CGFloat) {
            expectMatch(name, live: height(skeleton, usable, usable: usable), skeleton: reserved, usable: usable)
        }
        check("tracks", TrackRowsSkeleton(count: 3), reserved: TrackRowsSkeleton.height(count: 3))
        check("collections", CollectionRowsSkeleton(count: 3), reserved: CollectionRowsSkeleton.height(count: 3))
        check("comments", CommentRowsSkeleton(count: 3), reserved: CommentRowsSkeleton.height(count: 3))
        check("posts", LikeCardsSkeleton(count: 3, outset: 4),
              reserved: LikeCardsSkeleton.height(count: 3, outset: 4, metrics: metrics))
        check("sets", SetCardsSkeleton(count: 2, outset: 4), reserved: SetCardsSkeleton.height(count: 2, outset: 4))
    }
}
#endif
