import SwiftUI

struct TrackRow: View {
    let track: SCTrack
    let player: PlayerEngine
    let queue: PlayQueue
    // After the cover, as the site places it: in front, it pushed every cover off the hero's edge.
    var index: Int?
    // As wide as the longest number, so a nine-track album has no blank column before its digits.
    var indexWidth: CGFloat = TrackRow.indexWidth(for: 99)
    // When History last heard it; nil everywhere else.
    var played: String?

    // A list that wants the content on its margin bleeds the highlight out by this much.
    static let inset: CGFloat = 10

    // Shared with the row's skeleton, so the two cannot drift apart.
    enum Metrics {
        static let artwork: CGFloat = 44
        static let spacing: CGFloat = 14
        static let lineSpacing: CGFloat = 3
        static let verticalPadding: CGFloat = 5
        static let genre: CGFloat = 120
        static let plays: CGFloat = 64
        static let played: CGFloat = 84
        static let like: CGFloat = 22
        static let duration: CGFloat = 40
        static let menu: CGFloat = 20
        static let genreFrom: CGFloat = 760
        static let playsFrom: CGFloat = 600
        static let playedFrom: CGFloat = 480
        static var height: CGFloat { artwork + verticalPadding * 2 }
    }

    static func indexWidth(for count: Int) -> CGFloat {
        CGFloat(String(max(count, 1)).count) * 8 + 1
    }

    @Environment(LibraryStore.self) private var library: LibraryStore?
    @State private var hovering = false
    // The row's own width, not the page's: beside a set's rail the tracklist is far narrower than the window.
    @State private var width: CGFloat = 900

    private var isCurrent: Bool { track.id == player.currentTrack?.id }

    var body: some View {
        HStack(spacing: Metrics.spacing) {
            artwork

            if let index {
                Text("\(index)")
                    .font(.system(size: 13)).monospacedDigit()
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .frame(width: indexWidth, alignment: .trailing)
            }

            titles
                .frame(maxWidth: .infinity, alignment: .leading)

            if width >= Metrics.genreFrom { genre }
            if width >= Metrics.playsFrom { plays }
            if let played, width >= Metrics.playedFrom {
                Text(played).frame(width: Metrics.played, alignment: .trailing)
            }
            likeButton
            Text(timeString(Double(track.duration) / 1000)).monospacedDigit()
                .frame(width: Metrics.duration, alignment: .trailing)
                .lockedLook(track)
            moreMenu
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, Self.inset)
        .padding(.vertical, Metrics.verticalPadding)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(isCurrent ? AnyShapeStyle(Color.scOrange.opacity(0.1))
                      : AnyShapeStyle(Color.primary.opacity(hovering ? 0.06 : 0)))
        )
        .contentShape(Rectangle())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onScrollSafeHover(resetOn: track.id) { hovering = $0 }
        .onTapGesture(count: 2) { play() }
        .help(track.lockNote ?? "")
        .trackContextMenu(track, player: player)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: Metrics.lineSpacing) {
            HStack(spacing: 6) {
                NavButton(value: track) {
                    Text(track.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                }
                .buttonStyle(.plain)
                AvailabilityBadge(track: track)
            }
            NavButton(value: track.user) {
                Text(track.artistLine).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .lockedLook(track)
    }

    private var artwork: some View {
        Button(action: artworkTapped) {
            ZStack {
                Artwork(track, size: .thumb)
                    .lockedLook(track)
                if hovering || isCurrent {
                    Color.black.opacity(0.35)
                    glyph
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!track.isPlayable)
        .frame(width: Metrics.artwork, height: Metrics.artwork)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    @ViewBuilder
    private var glyph: some View {
        if !track.isPlayable {
            Image(systemName: "lock.fill").font(.system(size: 14)).foregroundStyle(.white)
        } else if isCurrent && !hovering {
            Image(systemName: "waveform")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.scOrange)
                .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
        } else {
            Image(systemName: isCurrent && player.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 16)).foregroundStyle(.white)
        }
    }

    @ViewBuilder
    private var genre: some View {
        if let genre = track.genre?.trimmingCharacters(in: .whitespaces), !genre.isEmpty {
            Text("# \(genre)")
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 8).frame(height: 20)
                .background(Capsule().fill(.primary.opacity(0.07)))
                .frame(width: Metrics.genre, alignment: .leading)
        } else {
            Color.clear.frame(width: Metrics.genre, height: 1)
        }
    }

    private var plays: some View {
        HStack(spacing: 4) {
            if let count = track.playbackCount, count > 0 {
                Image(systemName: "play.fill").imageScale(.small)
                Text(countString(count)).monospacedDigit()
            }
        }
        .frame(width: Metrics.plays, alignment: .leading)
    }

    @ViewBuilder
    private var likeButton: some View {
        let liked = library?.isLiked(track) ?? false
        Button { library?.toggleLike(track) } label: {
            Image(systemName: liked ? "heart.fill" : "heart")
                .foregroundStyle(liked ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: Metrics.like, height: Metrics.like)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(liked || hovering ? 1 : 0)
        .disabled(library == nil)
        .help(liked ? "Unlike" : "Like")
    }

    // Built only under the pointer, so a long list does not carry a menu control in every row.
    @ViewBuilder
    private var moreMenu: some View {
        if hovering {
            Menu {
                TrackMenuContent(track: track, player: player)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .frame(width: Metrics.menu)
        } else {
            Color.clear.frame(width: Metrics.menu, height: 1)
        }
    }

    private func artworkTapped() {
        if isCurrent { player.togglePlayPause() } else { play() }
    }

    private func play() {
        Task { await queue.start(track, on: player) }
    }
}

struct UserRow: View {
    let user: SCUser

    var body: some View {
        HStack(spacing: 10) {
            Artwork(user, size: .thumb)
                .frame(width: 44, height: 44)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                VerifiedName(user, seal: .caption2, spacing: 4)
                Text("Artist · \(countString(user.followersCount ?? 0)) followers")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

struct StreamItemView: View {
    let item: SCStreamItem
    let model: AppModel
    let queue: PlayQueue

    static func warm(_ items: [SCStreamItem]) {
        LikeCard.warm(items.compactMap { if case .track(let track) = $0.content { track } else { nil } })
    }

    static func heightVariant(of item: SCStreamItem) -> AnyHashable {
        switch item.content {
        case .track(let track): ["track", LikeCard.heightVariant(of: track)] as [AnyHashable]
        case .playlist(let playlist): SetCard.heightVariant(of: playlist)
        }
    }

    var body: some View {
        // A post is the same card wherever it appears — the feed, an artist's All tab, their
        // reposts. A repost is not a different shape with a banner over it: the reposter goes
        // into the byline beside the author, which is how the site reads.
        Group {
            switch item.content {
            case .track(let track):
                LikeCard(track: track, player: model.player, queue: queue,
                         reposter: item.reposter)
            case .playlist(let playlist):
                SetCard(playlist: playlist, model: model, reposter: item.reposter)
                    // A recycled cell would carry one set's spinner onto the next.
                    .id(playlist.id)
            }
        }
        .padding(.vertical, 4)
    }
}
