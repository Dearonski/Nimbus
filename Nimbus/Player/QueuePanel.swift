import SwiftUI

struct QueueButton: View {
    @Binding var isVisible: Bool

    var body: some View {
        // 18 against the 17pt symbols beside it — see the note on `RepeatMark`'s frame. Nudged by eye:
        // the wide volume glyph crowds it from the right, and its two full bars make it sit low.
        Button { isVisible.toggle() } label: {
            QueueMark().frame(width: 18, height: 18).offset(x: -1, y: -0.5)
        }
            // AppKit's label colour, not SwiftUI's `.primary`: on glass the semantic colour reaches
            // a shape's fill as its vibrant variant, and the mark came out at 102 against the 255 of
            // the symbols beside it. Symbols are drawn from the same colour and stay bright.
            .foregroundStyle(isVisible ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(nsColor: .labelColor)))
    }
}

/// Queue as a trailing inspector column: it takes room from the detail view rather than covering it,
/// which is how Music's Playing Next behaves — the content reflows, nothing is hidden underneath.
struct QueuePanel: View {
    static let rowHeight: CGFloat = 52

    let player: PlayerEngine
    let onClose: () -> Void
    /// Lets a #Preview render the dragging state, which has no pointer to produce it.
    var previewDrag: (id: Int, y: CGFloat)? = nil

    private static let contentSpace = "queueContent"
    fileprivate static let listPadding: CGFloat = 4
    private static let animatedScrollRows = 6

    /// Row being dragged and where the pointer is inside the list's own content. Tracking the
    /// pointer rather than the travelled distance keeps the row under the cursor even while the
    /// list auto-scrolls beneath it.
    @State private var draggingID: Int?
    @State private var pointerY: CGFloat = 0
    @State private var scroll = ScrollOffset()
    @State private var scrolledIndex: Int?
    // The gap a track from a list would drop into, counted in rows from the top.
    @State private var dropGap: Int?

    /// No count in the header: the liked-track ids include deleted and private tracks that
    /// `/tracks?ids=` never returns, so any exact figure would tick downwards as the tail resolves.
    private var hasUpcoming: Bool {
        player.currentIndex + 1 < player.queue.count || player.pendingCount > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()

            if player.queue.isEmpty {
                empty
            } else {
                queueList
            }
        }
        .animation(.snappy(duration: 0.15), value: dropGap)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("Playing Next").font(.system(size: 13, weight: .semibold))

            Spacer(minLength: 8)

            Button("Clear") { player.clearUpcoming() }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(hasUpcoming ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                .disabled(!hasUpcoming)

            Button(action: onClose) { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var empty: some View {
        VStack(spacing: 6) {
            QueueMark().frame(width: 26, height: 26).foregroundStyle(.tertiary)
            Text("Queue is empty").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onDrop(of: [TrackDrag.type], isTargeted: nil) {
            guard let track = TrackDrag.take($0), track.isPlayable else { return false }
            player.playLater(track)
            return true
        }
    }

    /// A plain stack rather than List: List's `.onMove` only reorders once the drag ends, while
    /// Music reflows the rows live under the pointer.
    private var queueList: some View {
        let triggers = player.queue.pagingTriggerIDs
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(player.queue) { track in
                        row(track, proxy: proxy)
                            .id(track.id)
                            .paginates(triggers.contains(track.id)) { await player.loadMoreQueue() }
                    }
                    FeedFooter(isLoading: player.isRefilling, padding: 8, size: 22)
                }
                .padding(.vertical, Self.listPadding)
                .coordinateSpace(.named(Self.contentSpace))
                .overlay(alignment: .top) {
                    if let dropGap {
                        Capsule().fill(.tint)
                            .frame(height: 2)
                            .padding(.horizontal, 14)
                            .offset(y: Self.listPadding + CGFloat(dropGap) * Self.rowHeight - 1)
                    }
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y
            } action: { _, offset in
                scroll.y = offset
            }
            // The dragged row is drawn here rather than in place: zIndex has no effect inside a
            // LazyVStack, so the row below it painted over the one being carried.
            .overlay(alignment: .top) {
                if let track = draggedTrack {
                    CarriedQueueRow(track: track, player: player, pointerY: activePointerY, scroll: scroll)
                        .allowsHitTesting(false)
                }
            }
            .onDrop(of: [TrackDrag.type], delegate: QueueDrop(player: player, scroll: scroll, gap: $dropGap))
            .task(id: player.currentTrack?.id) {
                guard draggingID == nil, let id = player.currentTrack?.id else { return }
                let index = player.currentIndex
                // Animating a far jump builds every row on the way, often while the panel slides in.
                if let scrolledIndex, abs(index - scrolledIndex) <= Self.animatedScrollRows {
                    withAnimation(.snappy) { proxy.scrollTo(id, anchor: .center) }
                } else {
                    proxy.scrollTo(id, anchor: .center)
                }
                scrolledIndex = index
            }
        }
    }

    private var activeDragID: Int? { draggingID ?? previewDrag?.id }
    private var activePointerY: CGFloat { draggingID != nil ? pointerY : (previewDrag?.y ?? 0) }

    private func row(_ track: SCTrack, proxy: ScrollViewProxy) -> some View {
        let isDragging = activeDragID == track.id
        let index = player.queue.firstIndex { $0.id == track.id }
        return QueueItemView(
            track: track,
            player: player,
            isCurrent: track.id == player.currentTrack?.id,
            isPlayed: index.map { $0 < player.currentIndex } ?? false,
            isDragging: isDragging,
            onJump: { jump(to: track) },
            onRemove: { remove(track) })
        .frame(height: Self.rowHeight)
        // Leaves the gap the other rows open around, while the row itself rides in the overlay.
        .opacity(isDragging ? 0 : 1)
        .gesture(dragGesture(track, proxy: proxy))
    }

    private var draggedTrack: SCTrack? {
        guard let id = activeDragID else { return nil }
        return player.queue.first { $0.id == id }
    }

    private func dragGesture(_ track: SCTrack, proxy: ScrollViewProxy) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.contentSpace))
            .onChanged { value in
                guard let index = player.queue.firstIndex(where: { $0.id == track.id }) else { return }
                draggingID = track.id
                pointerY = value.location.y

                let row = (pointerY - Self.listPadding) / Self.rowHeight
                let target = min(max(Int(row), 0), player.queue.count - 1)
                guard target != index else { return }
                withAnimation(.snappy(duration: 0.18)) {
                    player.moveInQueue(from: IndexSet(integer: index),
                                       to: target > index ? target + 1 : target)
                }
                // Keeps a long queue reachable: dragging alone never scrolls the list, so the row
                // could only travel as far as the visible part of the panel.
                proxy.scrollTo(track.id)
            }
            .onEnded { _ in
                withAnimation(.snappy(duration: 0.18)) { draggingID = nil }
            }
    }

    private func jump(to track: SCTrack) {
        guard let index = player.queue.firstIndex(where: { $0.id == track.id }) else { return }
        Task { await player.jump(to: index) }
    }

    private func remove(_ track: SCTrack) {
        guard let index = player.queue.firstIndex(where: { $0.id == track.id }) else { return }
        withAnimation(.snappy(duration: 0.2)) {
            player.removeFromQueue(atOffsets: IndexSet(integer: index))
        }
    }
}

private struct QueueDrop: DropDelegate {
    let player: PlayerEngine
    let scroll: ScrollOffset
    @Binding var gap: Int?

    private func row(at info: DropInfo) -> Int {
        let y = info.location.y + scroll.y - QueuePanel.listPadding
        let nearest = Int((y / QueuePanel.rowHeight).rounded())
        return min(max(nearest, player.currentIndex + 1), player.queue.count)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let row = row(at: info)
        if gap != row { gap = row }
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) { gap = nil }

    func performDrop(info: DropInfo) -> Bool {
        gap = nil
        guard let track = TrackDrag.take(info.itemProviders(for: [TrackDrag.type])), track.isPlayable else { return false }
        withAnimation(.snappy(duration: 0.2)) { player.insert(track, at: row(at: info)) }
        return true
    }
}

// Read only by the carried row: a scroll offset read in the panel's body re-ran it on every scroll step.
@Observable
private final class ScrollOffset {
    var y: CGFloat = 0
}

private struct CarriedQueueRow: View {
    let track: SCTrack
    let player: PlayerEngine
    let pointerY: CGFloat
    let scroll: ScrollOffset

    var body: some View {
        QueueItemView(
            track: track,
            player: player,
            isCurrent: track.id == player.currentTrack?.id,
            isDragging: true,
            onJump: {})
        .frame(height: QueuePanel.rowHeight)
        .scaleEffect(1.02)
        .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
        .offset(y: pointerY - scroll.y - QueuePanel.rowHeight / 2)
    }
}

struct QueueItemView: View {
    let track: SCTrack
    let player: PlayerEngine
    let isCurrent: Bool
    var isPlayed = false
    var isDragging = false
    let onJump: () -> Void
    var onRemove: () -> Void = {}

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            // Click the artwork to jump; the rest of the row stays free for drag-to-reorder.
            Button(action: onJump) {
                ZStack {
                    Artwork(track, size: .thumb)
                    if hovering && !isDragging {
                        Color.black.opacity(0.4)
                        Image(systemName: "play.fill").foregroundStyle(.white).font(.system(size: 14))
                    }
                }
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).lineLimit(1)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                Text(track.artistLine).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }

            Spacer(minLength: 8)

            if isCurrent {
                Image(systemName: "speaker.wave.2.fill").font(.caption).foregroundStyle(.tint)
            }

            Button(action: onRemove) { Image(systemName: "xmark") }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .opacity(hovering && !isDragging ? 1 : 0)

            Image(systemName: "line.3.horizontal")
                .font(.system(size: 13))
                .foregroundStyle(.tertiary)
                .opacity(hovering || isDragging ? 1 : 0)
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                // Opaque while carried: a translucent fill lets the row underneath read straight
                // through the one being dragged.
                .fill(isDragging
                      ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
                      : AnyShapeStyle(Color.primary.opacity(hovering ? 0.05 : 0)))
                .overlay {
                    if isDragging {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                    }
                }
                .padding(.horizontal, 6)
        }
        .contentShape(Rectangle())
        // Played rows stay in the list but recede — the panel is a history as much as a plan, and
        // dimming is what says which half you are looking at. Hovering brings one back to full so
        // its remove and drag affordances stay legible.
        .opacity(isPlayed && !hovering && !isDragging ? 0.45 : 1)
        .trackContextMenu(track, player: player)
        .onScrollSafeHover { hovering = $0 }
    }
}
