import SwiftUI

extension View {
    func trackContextMenu(_ track: SCTrack, player: PlayerEngine) -> some View {
        modifier(TrackContextMenu(track: track, player: player))
    }

    // What every track in a list or a grid answers to: a right-click and a drag.
    func trackActions(_ track: SCTrack, player: PlayerEngine, dragsAsChip: Bool = true) -> some View {
        trackContextMenu(track, player: player).trackDragSource(track, asChip: dragsAsChip)
    }
}

/// Everything a track can do that isn't worth a button of its own — the row itself keeps only play,
/// like and repost, the way SoundCloud does. Shared so a right-click and the track page's "⋯"
/// button never drift apart.
struct TrackMenuContent: View {
    let track: SCTrack
    let player: PlayerEngine

    @Environment(LibraryStore.self) private var library: LibraryStore?
    @Environment(\.playlistTrackRemoval) private var removal

    private var isLiked: Bool { library?.isLiked(track) ?? false }
    private var isReposted: Bool { library?.isReposted(track) ?? false }
    private var url: URL? { URL(string: track.permalinkURL) }

    var body: some View {
        Button(isLiked ? "Unlike" : "Like",
               systemImage: isLiked ? "heart.slash" : "heart") {
            library?.toggleLike(track)
        }
        Button(isReposted ? "Remove Repost" : "Repost",
               systemImage: "arrow.2.squarepath") {
            library?.toggleRepost(track)
        }

        Divider()

        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
            player.playNext(track)
        }
        .disabled(!track.isPlayable)
        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
            player.playLater(track)
        }
        .disabled(!track.isPlayable)

        Divider()

        AddToPlaylistMenu(track: track, player: player)
        if let removal {
            Button("Remove from This Playlist", systemImage: "minus.circle") { removal.remove(track) }
        }

        Divider()

        if let url { LinkMenuItems(url: url) }
    }
}

private struct TrackContextMenu: ViewModifier {
    let track: SCTrack
    let player: PlayerEngine

    func body(content: Content) -> some View {
        content.contextMenu { TrackMenuContent(track: track, player: player) }
    }
}
