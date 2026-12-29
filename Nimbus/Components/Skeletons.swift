import SwiftUI

/// Deterministic jitter: a column of identical bars reads as a table, not as text.
private func jitter(_ index: Int, _ widths: [CGFloat]) -> CGFloat {
    widths[index % widths.count]
}

// MARK: - Rows

struct TrackRowsSkeleton: View {
    var count = 8
    // Set for a numbered list, to the width its numbers take.
    var indexWidth: CGFloat?
    var showsPlayed = false

    static let spacing: CGFloat = 2

    static func height(count: Int) -> CGFloat {
        CGFloat(count) * TrackRow.Metrics.height + CGFloat(max(count - 1, 0)) * spacing
    }

    @State private var width: CGFloat = 900

    private typealias Metrics = TrackRow.Metrics

    var body: some View {
        SkeletonGroup {
            VStack(spacing: Self.spacing) {
                ForEach(0..<count, id: \.self, content: row)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func row(_ index: Int) -> some View {
        HStack(spacing: Metrics.spacing) {
            SkeletonBox(cornerRadius: 6).frame(width: Metrics.artwork, height: Metrics.artwork)
            if let indexWidth {
                SkeletonLine(width: min(indexWidth, 9), textSize: 13).frame(width: indexWidth, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: Metrics.lineSpacing) {
                SkeletonLine(width: jitter(index, [212, 148, 256, 176]), textSize: 13)
                SkeletonLine(width: jitter(index, [104, 138, 92, 120]), textSize: 12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if width >= Metrics.genreFrom {
                SkeletonBox(cornerRadius: 10).frame(width: jitter(index, [72, 94, 60, 82]), height: 20)
                    .frame(width: Metrics.genre, alignment: .leading)
            }
            if width >= Metrics.playsFrom {
                SkeletonLine(width: 40, textSize: 12).frame(width: Metrics.plays, alignment: .leading)
            }
            if showsPlayed, width >= Metrics.playedFrom {
                SkeletonLine(width: 58, textSize: 12).frame(width: Metrics.played, alignment: .trailing)
            }
            Color.clear.frame(width: Metrics.like, height: 1)
            SkeletonLine(width: 28, textSize: 12).frame(width: Metrics.duration, alignment: .trailing)
            Color.clear.frame(width: Metrics.menu, height: 1)
        }
        .padding(.horizontal, TrackRow.inset)
        .frame(height: Metrics.height)
    }
}

/// Mirrors `ChartRow`, rank column included — that block is the page's strongest vertical, and
/// leaving it out makes the real list jump sideways when it lands.
struct ChartRowsSkeleton: View {
    var count = 5

    var body: some View {
        SkeletonGroup {
            VStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { index in
                    HStack(spacing: 12) {
                        SkeletonBox(cornerRadius: 3).frame(width: jitter(index, [12, 14, 13, 15, 14]), height: 21)
                            .frame(width: ChartRow.rankWidth(for: count), alignment: .trailing)
                        SkeletonBox(cornerRadius: 6).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            SkeletonLine(width: jitter(index, [214, 156, 262, 188, 172]), textSize: 14)
                            SkeletonLine(width: jitter(index, [96, 124, 88, 110, 132]), textSize: 12)
                        }
                        Spacer(minLength: 12)
                        SkeletonLine(width: 34, textSize: 11).frame(width: 52, alignment: .trailing)
                        SkeletonLine(width: 28, textSize: 12).frame(width: 44, alignment: .trailing)
                    }
                    .padding(.horizontal, ChartRow.inset)
                    .frame(height: 52)
                }
            }
        }
    }
}

struct CollectionRowsSkeleton: View {
    var count = 8

    static let spacing: CGFloat = 2

    static func height(count: Int) -> CGFloat {
        CGFloat(count) * CollectionRow.Metrics.height + CGFloat(max(count - 1, 0)) * spacing
    }

    private typealias Metrics = CollectionRow.Metrics

    var body: some View {
        SkeletonGroup {
            VStack(spacing: Self.spacing) {
                ForEach(0..<count, id: \.self) { index in
                    HStack(spacing: Metrics.spacing) {
                        SkeletonBox(cornerRadius: 7).frame(width: Metrics.artwork, height: Metrics.artwork)
                        VStack(alignment: .leading, spacing: Metrics.lineSpacing) {
                            SkeletonLine(width: jitter(index, [186, 132, 224, 158]), textSize: 13)
                            SkeletonLine(width: jitter(index, [96, 118, 82, 106]), textSize: 12)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        SkeletonLine(width: 48, textSize: 12).frame(width: Metrics.kind, alignment: .leading)
                        SkeletonLine(width: 52, textSize: 12).frame(width: Metrics.tracks, alignment: .trailing)
                        SkeletonLine(width: 46, textSize: 12).frame(width: Metrics.length, alignment: .trailing)
                        SkeletonLine(width: 68, textSize: 12).frame(width: Metrics.age, alignment: .trailing)
                    }
                    .padding(.horizontal, CollectionRow.inset)
                    .frame(height: Metrics.height)
                }
            }
        }
    }
}

struct CommentRowsSkeleton: View {
    var count = 5

    private static let rowHeight: CGFloat = 82

    static func height(count: Int) -> CGFloat { CGFloat(count) * rowHeight }

    var body: some View {
        SkeletonGroup {
            VStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { index in
                    HStack(alignment: .top, spacing: 12) {
                        SkeletonDisc().frame(width: 32, height: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            SkeletonLine(width: jitter(index, [164, 132, 188, 148]), textSize: 12.5)
                            SkeletonLine(width: jitter(index, [286, 172, 344, 228]), textSize: 13)
                            SkeletonLine(width: 32, textSize: 11.5).padding(.top, 4)
                        }
                        Spacer(minLength: 8)
                        SkeletonDisc().frame(width: 14, height: 14).frame(width: 28)
                    }
                    .padding(.vertical, 12)
                    .frame(height: Self.rowHeight, alignment: .top)
                    .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.05)).frame(height: 1) }
                }
            }
        }
    }
}

struct ActivityRowsSkeleton: View {
    var count = 5

    var body: some View {
        SkeletonGroup {
            VStack(spacing: 2) {
                ForEach(0..<count, id: \.self) { index in
                    HStack(spacing: 12) {
                        SkeletonDisc().frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            // Most headlines run to a second line: who, what, and the track's name.
                            VStack(alignment: .leading, spacing: 0) {
                                SkeletonLine(width: jitter(index, [204, 188, 228, 196]), textSize: 13)
                                SkeletonLine(width: jitter(index, [92, 128, 74, 110]), textSize: 13)
                            }
                            SkeletonLine(width: 58, textSize: 11)
                        }
                        Spacer(minLength: 12)
                        SkeletonBox(cornerRadius: 5).frame(width: 44, height: 44)
                    }
                    .padding(.horizontal, ActivityRow.inset)
                    .padding(.vertical, 8)
                }
            }
        }
    }
}

struct PillGridSkeleton: View {
    let count: Int
    let columns: [GridItem]
    var spacing: CGFloat = 12

    @Environment(\.metrics) private var metrics

    var body: some View {
        SkeletonGroup {
            LazyVGrid(columns: columns, spacing: spacing) {
                ForEach(0..<count, id: \.self) { index in
                    HStack(spacing: 12) {
                        SkeletonBox(cornerRadius: 6).frame(width: metrics.rowArtwork, height: metrics.rowArtwork)
                        VStack(alignment: .leading, spacing: 2) {
                            SkeletonLine(width: jitter(index, [138, 104, 156, 122]), textSize: 13)
                            SkeletonLine(width: jitter(index, [72, 90, 64, 82]), textSize: 11)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(6)
                    .frame(height: metrics.rowArtwork + 12)
                    .background(Color.primary.opacity(0.04), in: .rect(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }
}

struct StatTilesSkeleton: View {
    static var height: CGFloat { SkeletonLine.lineHeight(19) + 2 + SkeletonLine.lineHeight(11) + 24 }

    var body: some View {
        SkeletonGroup {
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { _ in SkeletonBox(cornerRadius: 10) }
            }
            .frame(height: Self.height)
        }
    }
}

// MARK: - Cards

struct CardGridSkeleton: View {
    var count = 12
    // As on `MediaCard`: the library's covers fill their column, the others keep the metrics' size.
    var fillsColumn = false
    // Set inside a `CardCollection`, whose columns are whole points wide; a lazy grid's are not.
    var fit: Fit?

    struct Fit {
        let columns: Int
        let width: CGFloat

        init(in room: CGFloat, metrics: ContentMetrics) {
            let spacing = CardGridSkeleton.columnSpacing
            columns = max(1, Int((room + spacing) / (metrics.card + spacing)))
            width = ((room - CGFloat(columns - 1) * spacing) / CGFloat(columns)).rounded(.down)
        }
    }

    static let columnSpacing: CGFloat = 18
    static let rowSpacing: CGFloat = 22

    @Environment(\.metrics) private var metrics

    private var columns: [GridItem] {
        guard let fit else { return [GridItem(.adaptive(minimum: metrics.card), spacing: Self.columnSpacing)] }
        return Array(repeating: GridItem(.fixed(fit.width), spacing: Self.columnSpacing, alignment: .center), count: fit.columns)
    }

    var body: some View {
        SkeletonGroup {
            LazyVGrid(columns: columns, alignment: fit == nil ? .center : .leading, spacing: Self.rowSpacing) {
                ForEach(0..<count, id: \.self) { CardSkeleton(index: $0, fillsColumn: fillsColumn) }
            }
        }
    }
}

private struct CardSkeleton: View {
    let index: Int
    var fillsColumn = false

    static var captionHeight: CGFloat { 8 + SkeletonLine.lineHeight(13) + 2 + SkeletonLine.lineHeight(11) }

    @Environment(\.metrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SkeletonBox(cornerRadius: 10)
                .frame(width: fillsColumn ? nil : metrics.card, height: fillsColumn ? nil : metrics.card)
                .aspectRatio(1, contentMode: .fit)
            VStack(alignment: .leading, spacing: 2) {
                SkeletonLine(width: metrics.card * jitter(index, [0.82, 0.64, 0.9, 0.72]), textSize: 13)
                SkeletonLine(width: metrics.card * jitter(index, [0.5, 0.66, 0.42, 0.58]), textSize: 11)
            }
        }
        .frame(width: fillsColumn ? nil : metrics.card, alignment: .leading)
    }
}

struct ShelfSkeleton: View {
    enum Shape { case square, wide, artists }

    var shape: Shape = .square
    // Nil when the shelf's name comes with its cards.
    var title: String?
    var titleSize: CGFloat = 20
    var spacing: CGFloat = 14

    @Environment(\.metrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if let title {
                SectionHeader(title: title, size: titleSize)
            } else {
                SkeletonGroup {
                    VStack(alignment: .leading, spacing: 3) {
                        SkeletonLine(width: 190, textSize: titleSize)
                        SkeletonLine(width: 130, textSize: 12)
                    }
                }
                .padding(.horizontal, gutter)
            }
            SkeletonGroup {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: shape == .artists ? 20 : 16) {
                        ForEach(0..<(shape == .artists ? 14 : 8), id: \.self, content: card)
                    }
                    .padding(.horizontal, gutter)
                }
                .scrollIndicators(.never)
                .scrollDisabled(true)
            }
        }
    }

    @ViewBuilder
    private func card(_ index: Int) -> some View {
        switch shape {
        case .square: CardSkeleton(index: index)
        case .wide: SkeletonBox(cornerRadius: 12).frame(width: metrics.wideCard.width, height: metrics.wideCard.height)
        case .artists: ArtistCircleSkeleton(index: index)
        }
    }
}

struct ArtistCirclesSkeleton: View {
    var count = 12

    // As many as are coming: a page that will scroll then has its scroll bar, and its width, from the start.
    static func count(expecting people: Int?) -> Int { min(max(people ?? 60, 1), 60) }

    @Environment(\.metrics) private var metrics

    var body: some View {
        SkeletonGroup {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.shelfAvatar + 24), spacing: 20)],
                      spacing: 24) {
                ForEach(0..<count, id: \.self) { ArtistCircleSkeleton(index: $0) }
            }
        }
    }
}

private struct ArtistCircleSkeleton: View {
    let index: Int

    @Environment(\.metrics) private var metrics

    var body: some View {
        VStack(spacing: 8) {
            SkeletonDisc().frame(width: metrics.shelfAvatar, height: metrics.shelfAvatar)
            VStack(spacing: 2) {
                SkeletonLine(width: metrics.shelfAvatar * jitter(index, [0.82, 0.6, 0.94, 0.7]), textSize: 12)
                SkeletonLine(width: metrics.shelfAvatar * 0.45, textSize: 11)
            }
        }
        .frame(width: metrics.shelfAvatar + 8)
    }
}

struct LikeCardsSkeleton: View {
    var count = 5
    // What a post adds around its card in the feed and on an artist's page.
    var outset: CGFloat = 0

    static let spacing: CGFloat = 20

    static func height(count: Int, outset: CGFloat, metrics: ContentMetrics) -> CGFloat {
        let card = metrics.listArtwork + (PostCardLayout.verticalPadding + outset) * 2
        return CGFloat(count) * card + CGFloat(max(count - 1, 0)) * spacing
    }

    @Environment(\.metrics) private var metrics

    var body: some View {
        SkeletonGroup {
            VStack(spacing: Self.spacing) {
                ForEach(0..<count, id: \.self) { index in
                    PostCard {
                        SkeletonBox(cornerRadius: 6)
                    } content: {
                        PostTitleSkeleton(index: index, showsGenre: true)
                            .frame(height: LikeCard.titleHeight, alignment: .top)
                        WaveformSkeleton(height: LikeCard.waveHeight(metrics))
                        HStack(spacing: 8) {
                            SkeletonBox(cornerRadius: 12).frame(width: 60, height: LikeCard.actionHeight)
                            SkeletonBox(cornerRadius: 12).frame(width: 60, height: LikeCard.actionHeight)
                            Spacer(minLength: 8)
                            SkeletonLine(width: 41, textSize: 11)
                            SkeletonLine(width: 25, textSize: 11)
                        }
                    }
                    .padding(.vertical, outset)
                }
            }
        }
    }
}

struct SetCardsSkeleton: View {
    var count = 3
    var outset: CGFloat = 0

    private static let lines = 5
    private static let lineHeight: CGFloat = 34

    static func height(count: Int, outset: CGFloat) -> CGFloat {
        let title = SkeletonLine.lineHeight(12) + 2 + SkeletonLine.lineHeight(15)
        let content = title + CGFloat(lines) * lineHeight + SkeletonLine.lineHeight(12) + PostCardLayout.spacing * 2
        let card = content + (PostCardLayout.verticalPadding + outset) * 2
        return CGFloat(count) * card + CGFloat(max(count - 1, 0)) * LikeCardsSkeleton.spacing
    }

    var body: some View {
        SkeletonGroup {
            VStack(spacing: LikeCardsSkeleton.spacing) {
                ForEach(0..<count, id: \.self) { index in
                    PostCard {
                        SkeletonBox(cornerRadius: 6)
                    } content: {
                        PostTitleSkeleton(index: index)
                        VStack(spacing: 0) {
                            ForEach(0..<Self.lines, id: \.self) { line in
                                HStack(spacing: 10) {
                                    SkeletonLine(width: 8, textSize: 12).frame(width: 18, alignment: .trailing)
                                    SkeletonBox(cornerRadius: 3).frame(width: 24, height: 24)
                                    SkeletonLine(width: jitter(index + line, [176, 132, 214, 158, 192]), textSize: 13)
                                    Spacer(minLength: 12)
                                    SkeletonLine(width: 40, textSize: 11)
                                }
                                .padding(.horizontal, 6)
                                .frame(height: Self.lineHeight)
                            }
                        }
                        HStack(spacing: 14) {
                            Spacer(minLength: 0)
                            SkeletonLine(width: 164, textSize: 12)
                        }
                    }
                    .padding(.vertical, outset)
                }
            }
        }
    }
}

private struct PostTitleSkeleton: View {
    let index: Int
    var showsGenre = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            SkeletonDisc().frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                SkeletonLine(width: jitter(index, [118, 92, 146, 104]), textSize: 12)
                SkeletonLine(width: jitter(index, [244, 178, 296, 210]), textSize: 15)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 6) {
                SkeletonLine(width: 58, textSize: 11)
                if showsGenre {
                    SkeletonFill(shape: Capsule()).frame(width: jitter(index, [75, 66, 58, 70]), height: 20)
                }
            }
        }
    }
}

/// The waveform strip, on `WaveformView`'s own geometry, so the real strip lands exactly where this
/// one stood.
private struct WaveformSkeleton: View {
    let height: CGFloat

    var body: some View {
        // Two shapes, not a view per bar: hundreds of them made AppKit re-union the window's drag region for seconds.
        let top = (height - WaveformView.centreGap) * WaveformView.topRatio
        VStack(spacing: WaveformView.centreGap) {
            SkeletonFill(shape: WaveformBars(hanging: false))
                .frame(height: top)
            SkeletonFill(shape: WaveformBars(hanging: true))
                .frame(height: height - WaveformView.centreGap - top)
                .opacity(0.5)
        }
        .frame(height: height)
    }
}

nonisolated private struct WaveformBars: Shape {
    /// The lower half: bars hang from the top edge instead of standing on the bottom one.
    var hanging: Bool

    func path(in rect: CGRect) -> Path {
        let slot = WaveformView.barWidth + WaveformView.barSpacing
        let count = max(Int(rect.width / slot), 1)
        var path = Path()
        for index in 0..<count {
            let height = max(Self.amplitude(index) * rect.height, hanging ? 1 : 2)
            path.addRect(CGRect(x: rect.minX + CGFloat(index) * slot,
                                y: hanging ? rect.minY : rect.maxY - height,
                                width: WaveformView.barWidth, height: height))
        }
        return path
    }

    /// Three detuned sines: one alone reads as a machine part, three read as a track.
    private static func amplitude(_ index: Int) -> CGFloat {
        let x = Double(index)
        let mixed = abs(sin(x * 0.34) * 0.45 + sin(x * 0.11) * 0.32 + sin(x * 0.83) * 0.23)
        return CGFloat(0.16 + 0.84 * pow(mixed, 0.75))
    }
}

/// Mirrors `FeaturedMix`: square cover beside eyebrow, title and the two buttons.
struct FeaturedMixSkeleton: View {
    @Environment(\.metrics) private var metrics

    var body: some View {
        SkeletonGroup {
            HStack(alignment: .top, spacing: 22) {
                SkeletonBox(cornerRadius: 12)
                    .frame(width: metrics.hero - 40, height: metrics.hero - 40)

                VStack(alignment: .leading, spacing: 8) {
                    SkeletonLine(width: 78, textSize: 11)
                    SkeletonLine(width: 306, textSize: 28)
                    SkeletonLine(width: 218, textSize: 13)
                    Spacer(minLength: 6)
                    HStack(spacing: 12) {
                        SkeletonButton(kind: .prominent) { Label("Play", systemImage: "play.fill").frame(minWidth: 72) }
                        SkeletonButton { Label("Shuffle", systemImage: "shuffle") }
                        SkeletonLine(width: 52, textSize: 12)
                    }
                    .controlSize(.large)
                }
                Spacer(minLength: 0)
            }
            .padding(20)
            .frame(height: metrics.hero)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.quaternary))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.primary.opacity(0.07))
            }
        }
    }
}

struct SetPageSkeleton: View {
    @Environment(\.metrics) private var metrics
    @Environment(PageRoom.self) private var room: PageRoom?

    private var showsRail: Bool { DetailLayout.showsRail(in: room, usable: metrics.usable) }
    private var artwork: CGFloat { showsRail ? DetailLayout.railWidth : 240 }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                hero.padding(.horizontal, gutter)
                TrackRowsSkeleton(count: 10, indexWidth: TrackRow.indexWidth(for: 50))
                    .padding(.leading, gutter - TrackRow.inset)
                    .padding(.trailing, gutter + ContentMetrics.heroInset - TrackRow.inset
                        + (showsRail ? DetailLayout.railWidth + 28 : 0))
            }
            .padding(.top, 10)
        }
        .standsForScrollingPage()
    }

    private var hero: some View {
        SkeletonGroup {
            HStack(alignment: .top, spacing: 22) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        SkeletonDisc().frame(width: 56, height: 56)
                        VStack(alignment: .leading, spacing: 5) {
                            SkeletonLine(width: 260, textSize: 24)
                            SkeletonLine(width: 150, textSize: 12.5)
                        }
                    }
                    Spacer(minLength: 12)
                    HStack(spacing: 8) {
                        SkeletonButton { Label("Shuffle", systemImage: "shuffle") }
                        SkeletonButton { Label("3.1K", systemImage: "heart") }
                        SkeletonButton(kind: .icon) { Image(systemName: "square.and.arrow.up") }
                        SkeletonButton(kind: .icon) { Image(systemName: "ellipsis") }
                    }
                    .controlSize(.large)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                SkeletonBox(cornerRadius: 10).frame(width: artwork, height: artwork)
            }
            .padding(ContentMetrics.heroInset)
            .frame(height: artwork + ContentMetrics.heroInset * 2)
            .background(.quaternary, in: .rect(cornerRadius: 16, style: .continuous))
        }
    }
}

// MARK: - In a list

extension ListPlaceholder {
    static func tracks(_ count: Int = 10, indexWidth: CGFloat? = nil, showsPlayed: Bool = false) -> Self {
        Self(height: TrackRowsSkeleton.height(count: count)) {
            TrackRowsSkeleton(count: count, indexWidth: indexWidth, showsPlayed: showsPlayed)
        }
    }

    static func collections(_ count: Int = 10) -> Self {
        Self(height: CollectionRowsSkeleton.height(count: count)) { CollectionRowsSkeleton(count: count) }
    }

    static func posts(_ count: Int = 5, outset: CGFloat = 0, metrics: ContentMetrics) -> Self {
        Self(height: LikeCardsSkeleton.height(count: count, outset: outset, metrics: metrics)) {
            LikeCardsSkeleton(count: count, outset: outset)
        }
    }

    static func sets(_ count: Int = 3, outset: CGFloat = 0) -> Self {
        Self(height: SetCardsSkeleton.height(count: count, outset: outset)) {
            SetCardsSkeleton(count: count, outset: outset)
        }
    }

    static func comments(_ count: Int = 5) -> Self {
        Self(height: CommentRowsSkeleton.height(count: count)) { CommentRowsSkeleton(count: count) }
    }

    static func grid(rows: Int = 3, fillsColumn: Bool = false, metrics: ContentMetrics) -> Self {
        // A legacy scroller narrows the list below the metrics' width, which can cost it a column.
        let width = metrics.usable - NSScroller.scrollerWidth(for: .regular, scrollerStyle: NSScroller.preferredScrollerStyle)
        let fit = CardGridSkeleton.Fit(in: width, metrics: metrics)
        let card = (fillsColumn ? fit.width : metrics.card) + CardSkeleton.captionHeight
        return Self(height: CGFloat(rows) * card + CGFloat(rows - 1) * CardGridSkeleton.rowSpacing) {
            CardGridSkeleton(count: rows * fit.columns, fillsColumn: fillsColumn, fit: fit)
        }
    }
}

#if DEBUG
#Preview("Skeletons") {
    ScrollView {
        VStack(alignment: .leading, spacing: 32) {
            ChartRowsSkeleton(count: 3)
            TrackRowsSkeleton(count: 3)
            CollectionRowsSkeleton(count: 2)
            LikeCardsSkeleton(count: 1)
            SetCardsSkeleton(count: 1)
            CommentRowsSkeleton(count: 2)
            ArtistCirclesSkeleton(count: 4)
        }
        .padding(24)
    }
    .frame(width: 900, height: 900)
}
#endif
