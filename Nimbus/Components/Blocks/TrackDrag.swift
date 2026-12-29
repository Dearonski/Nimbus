import Nuke
import SwiftUI
import UniformTypeIdentifiers

// A track on its way out of a list: a link for other apps, the track itself for Nimbus's own targets.
@MainActor
enum TrackDrag {
    static let type = UTType(exportedAs: "io.github.dearonski.nimbus.track")
    // The pasteboard carries only the id: a drop needs the whole track, at once, and it never left the process.
    private static var carried: SCTrack?

    static func provider(for track: SCTrack) -> NSItemProvider {
        carried = track
        let provider = URL(string: track.permalinkURL).map { NSItemProvider(object: $0 as NSURL) } ?? NSItemProvider()
        provider.suggestedName = track.title
        let id = Data(String(track.id).utf8)
        provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .ownProcess) { done in
            done(id, nil)
            return nil
        }
        return provider
    }

    static func take(_ providers: [NSItemProvider]) -> SCTrack? {
        guard providers.contains(where: { $0.hasItemConformingToTypeIdentifier(type.identifier) }) else { return nil }
        defer { carried = nil }
        return carried
    }
}

extension View {
    // The chip lands under the pointer only in a `ScrollAwareHostingView`; anywhere else the view goes as it is.
    @ViewBuilder
    func trackDragSource(_ track: SCTrack, asChip: Bool = true) -> some View {
        if asChip {
            onDrag { TrackDrag.provider(for: track) } preview: { TrackDragPreview(track: track) }
        } else {
            onDrag { TrackDrag.provider(for: track) }
        }
    }
}

private struct TrackDragPreview: View {
    let track: SCTrack

    // The preview is photographed once, as the drag starts: a cover that loads by itself is always too late for it.
    private var loadedCover: NSImage? {
        [ArtworkSize.thumb, .mid, .hero].lazy
            .compactMap { track.coverURL.liveArtwork.scArtwork($0) }
            .compactMap { ImagePipeline.shared.cache[ImageRequest(url: $0)]?.image }
            .first
    }

    @ViewBuilder
    private var cover: some View {
        if let loadedCover {
            Image(nsImage: loadedCover).resizable().aspectRatio(contentMode: .fill)
        } else {
            SCGradient(index: SCGradient.index(for: track.id))
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            cover
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(track.title).font(.system(size: 12, weight: .medium))
                Text(track.artistLine).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
        .padding(6)
        .frame(maxWidth: 240, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 8, style: .continuous))
    }
}
