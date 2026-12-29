import SwiftUI

extension LibraryStore {
    func origin(of playlist: SCPlaylist) -> CollectionOrigin {
        if playlist.isSystem, playlist.madeFor != nil { return .madeForYou }
        if let me = meUser, !playlist.isSystem, playlist.user?.id == me.id { return .created }
        return .liked
    }
}

extension SCPlaylist {
    // The site marks each set in the library by how it got there; a public one of your own carries nothing.
    func originSymbol(_ origin: CollectionOrigin) -> String? {
        switch origin {
        case .created: isPrivate ? "lock.fill" : nil
        case .liked: "heart.fill"
        case .madeForYou: "sparkles"
        }
    }

    func originLine(_ origin: CollectionOrigin) -> String {
        let tracks = "\(trackCount) track\(trackCount == 1 ? "" : "s")"
        switch origin {
        case .madeForYou: return "Made for you"
        case .created: return "\(tracks) · \(isPrivate ? "Private" : "Public")"
        case .liked:
            if isStation { return user?.username ?? tracks }
            if isAlbum, let year = releaseYear, let author = user?.username { return "\(author) · \(year)" }
            return user?.username.lowercased() == "soundcloud" ? tracks : user?.username ?? tracks
        }
    }

    fileprivate var releaseYear: String? {
        (releaseDate ?? createdAt).flatMap(SCTrack.parseDate).map { String(Calendar.current.component(.year, from: $0)) }
    }
}

private struct OriginTitle: View {
    let playlist: SCPlaylist
    let origin: CollectionOrigin
    let size: CGFloat
    var weight: Font.Weight = .medium
    var symbolFirst = true

    var body: some View {
        HStack(spacing: 5) {
            if symbolFirst { symbol }
            Text(playlist.title).font(.system(size: size, weight: weight)).lineLimit(1)
            if !symbolFirst { symbol }
        }
    }

    @ViewBuilder
    private var symbol: some View {
        if let name = playlist.originSymbol(origin) {
            Image(systemName: name)
                .font(.system(size: size - 3))
                .foregroundStyle(origin == .created ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
        }
    }
}

struct CollectionCard: View {
    let playlist: SCPlaylist
    let origin: CollectionOrigin
    let model: AppModel

    @State private var isStarting = false

    var body: some View {
        MediaCard(isBusy: isStarting, identity: playlist.id, fillsColumn: true, play: play) {
            Artwork(playlist, size: .hero)
        } caption: {
            NavButton(value: playlist) {
                VStack(alignment: .leading, spacing: 2) {
                    OriginTitle(playlist: playlist, origin: origin, size: 13)
                    Text(playlist.originLine(origin))
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func play() {
        guard !isStarting else { return }
        isStarting = true
        Task {
            defer { isStarting = false }
            await model.play(playlist)
        }
    }
}

struct CollectionRow: View {
    let playlist: SCPlaylist
    let origin: CollectionOrigin
    let model: AppModel

    static let inset: CGFloat = 10

    // Shared with the row's skeleton, so the two cannot drift apart.
    enum Metrics {
        static let artwork: CGFloat = 48
        static let spacing: CGFloat = 14
        static let lineSpacing: CGFloat = 3
        static let verticalPadding: CGFloat = 5
        static let kind: CGFloat = 84
        static let tracks: CGFloat = 76
        static let length: CGFloat = 76
        static let age: CGFloat = 104
        static var height: CGFloat { artwork + verticalPadding * 2 }
    }

    @State private var hovering = false
    @State private var isStarting = false

    var body: some View {
        NavButton(value: playlist) {
            HStack(spacing: Metrics.spacing) {
                cover
                VStack(alignment: .leading, spacing: Metrics.lineSpacing) {
                    OriginTitle(playlist: playlist, origin: origin, size: 13, weight: .semibold, symbolFirst: false)
                        .foregroundStyle(.primary)
                    Text(playlist.originLine(origin)).font(.system(size: 12)).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(playlist.isStation ? "Station" : playlist.kindLabel)
                    .frame(width: Metrics.kind, alignment: .leading)
                Text("\(playlist.trackCount) track\(playlist.trackCount == 1 ? "" : "s")").monospacedDigit()
                    .frame(width: Metrics.tracks, alignment: .trailing)
                Text(length).monospacedDigit()
                    .frame(width: Metrics.length, alignment: .trailing)
                Text(SCTrack.ageLabel(of: playlist.lastModified ?? playlist.createdAt) ?? "")
                    .frame(width: Metrics.age, alignment: .trailing)
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, Self.inset)
            .padding(.vertical, Metrics.verticalPadding)
            .background(RoundedRectangle(cornerRadius: 9).fill(.primary.opacity(hovering ? 0.06 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onScrollSafeHover(resetOn: playlist.id) { hovering = $0 }
    }

    private var length: String {
        guard let duration = playlist.duration, duration > 0 else { return "" }
        return Duration.milliseconds(duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    private var cover: some View {
        Button(action: play) {
            ZStack {
                Artwork(playlist, size: .thumb)
                ZStack {
                    Color.black.opacity(0.35)
                    if isStarting {
                        FaderLoader(size: 16, rail: .white.opacity(0.4), knob: .white)
                    } else {
                        Image(systemName: "play.fill").font(.system(size: 14)).foregroundStyle(.white)
                    }
                }
                .opacity(hovering || isStarting ? 1 : 0)
            }
            .frame(width: Metrics.artwork, height: Metrics.artwork)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func play() {
        guard !isStarting else { return }
        isStarting = true
        Task {
            defer { isStarting = false }
            await model.play(playlist)
        }
    }
}
