#if DEBUG
import SwiftUI

struct CatalogComponents: View {
    let page: CatalogPage.Component
    let model: AppModel

    var body: some View {
        switch page {
        case .controls: CatalogControls(model: model)
        case .feedback: CatalogFeedback()
        case .artwork: CatalogMedia(model: model)
        case .rows: CatalogRows(model: model)
        case .blocks: CatalogBlocks(model: model)
        case .waveform: CatalogWaveforms(model: model)
        case .player: CatalogPlayer(model: model)
        case .banners: CatalogBanners(model: model)
        }
    }
}

private var data: CatalogData { .shared }

private struct CatalogControls: View {
    let model: AppModel
    @State private var sort = LikesSort.recent
    @State private var genre = SCGenre.charts[4]
    @State private var queueVisible = false
    @State private var volume = 0.6

    var body: some View {
        CatalogSheet(title: "Controls", subtitle: "Glass buttons and tabs live in Foundations → Glass.") {
            Specimen(name: "SortMenu", file: "DesignSystem/Controls/SortMenu.swift") {
                HStack(spacing: 16) {
                    SortMenu(selection: $sort, options: LikesSort.allCases, title: \.rawValue)
                    SortMenu(selection: $sort, options: LikesSort.allCases, title: \.rawValue, iconOnly: true)
                }
            }
            Specimen(name: "GenreChipsRow", file: "Components/Blocks/Shelf.swift") {
                GenreChipsRow(selection: $genre)
            }
            Specimen(name: "PlayFAB", file: "DesignSystem/Media/MediaCard.swift", note: "idle · starting · playing") {
                HStack(spacing: 18) {
                    PlayFAB(size: 44)
                    PlayFAB(size: 44, isStarting: true)
                    PlayFAB(size: 44, isPlaying: true)
                    PlayFAB(size: 30)
                }
            }
            Specimen(name: "PlayerButtonStyle", file: "DesignSystem/Controls/PlayerButtonStyle.swift",
                     note: "Pill and full-screen player buttons. They live in Player/, not in the kit.") {
                HStack(spacing: 14) {
                    SkipButton(forward: false) {}
                    Button {} label: { Image(systemName: "play.fill").font(.system(size: 22)) }
                        .buttonStyle(PlayerButtonStyle(animatesPress: false))
                    SkipButton(forward: true) {}
                    Divider().frame(height: 24)
                    PlayerModeButton(isOn: true, action: {}) { Image(systemName: "shuffle") }
                    PlayerModeButton(isOn: false, action: {}) { Image(systemName: "shuffle") }
                    PlayerModeButton(isOn: true, action: {}) { RepeatGlyph(one: false) }
                    PlayerModeButton(isOn: true, action: {}) { RepeatGlyph(one: true) }
                    Divider().frame(height: 24)
                    QueueButton(isVisible: $queueVisible)
                    VolumeButton(volume: $volume)
                }
                .buttonStyle(PlayerButtonStyle())
            }
            Specimen(name: "QueueMark / RepeatMark", file: "DesignSystem/Controls/PlayerGlyphs.swift", usageKey: "QueueMark") {
                HStack(spacing: 24) {
                    QueueMark().frame(width: 17, height: 17)
                    QueueMark().frame(width: 44, height: 44)
                    RepeatMark().frame(width: 17, height: 17)
                    RepeatMark().frame(width: 44, height: 44)
                }
            }
        }
    }
}

private struct CatalogFeedback: View {
    var body: some View {
        CatalogSheet(title: "Loading & Errors") {
            Specimen(name: "FaderLoader", file: "DesignSystem/Feedback/FaderLoader.swift") {
                HStack(spacing: 24) {
                    FaderLoader(size: 16)
                    FaderLoader(size: 30)
                    FaderLoader(size: 30, phaseOverride: 0.5)
                }
            }
            Specimen(name: "FeedFooter", file: "DesignSystem/Feedback/Paging.swift", note: "loading more · load-more error") {
                VStack(spacing: 12) {
                    FeedFooter(isLoading: true)
                    FeedFooter(isLoading: false, error: "The Internet connection appears to be offline.") {}
                }
            }
            Specimen(name: "LoadFailure", file: "DesignSystem/Feedback/Paging.swift") {
                LoadFailure(message: "The Internet connection appears to be offline.") {}
                    .frame(height: 220)
            }
            Specimen(name: "Skeletons", file: "Components/Skeletons.swift", usageKey: "TrackRowsSkeleton") {
                VStack(alignment: .leading, spacing: 24) {
                    StateCaption("TrackRowsSkeleton") { TrackRowsSkeleton(count: 3) }
                    StateCaption("ChartRowsSkeleton") { ChartRowsSkeleton(count: 3) }
                    StateCaption("CollectionRowsSkeleton") { CollectionRowsSkeleton(count: 2) }
                    StateCaption("CardGridSkeleton") { CardGridSkeleton(count: 6) }
                    StateCaption("ArtistCirclesSkeleton") { ArtistCirclesSkeleton(count: 6) }
                    StateCaption("LikeCardsSkeleton") { LikeCardsSkeleton(count: 1) }
                    StateCaption("SetCardsSkeleton") { SetCardsSkeleton(count: 1) }
                    StateCaption("CommentRowsSkeleton") { CommentRowsSkeleton(count: 2) }
                    StateCaption("ActivityRowsSkeleton") { ActivityRowsSkeleton(count: 2).frame(width: 388) }
                    StateCaption("StatTilesSkeleton") { StatTilesSkeleton().frame(width: 320) }
                    StateCaption("ShelfSkeleton") { ShelfSkeleton() }
                    StateCaption("FeaturedMixSkeleton") { FeaturedMixSkeleton() }
                }
            }
            Specimen(name: "Skeleton primitives", file: "DesignSystem/Feedback/Skeleton.swift", usageKey: "SkeletonGroup") {
                SkeletonGroup {
                    HStack(spacing: 12) {
                        SkeletonBox().frame(width: 48, height: 48)
                        SkeletonDisc().frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            SkeletonLine(width: 180, textSize: 13)
                            SkeletonLine(width: 120, textSize: 11)
                        }
                    }
                }
            }
            Specimen(name: "ContentUnavailableView", note: "Empty states are the system view; see the screens in the Empty variant.",
                     usageKey: "-") {
                ContentUnavailableView("No likes yet", systemImage: "heart", description: Text("Tracks you like on SoundCloud show up here."))
                    .frame(height: 200)
            }
        }
    }
}

private struct CatalogMedia: View {
    let model: AppModel

    var body: some View {
        let queue = PlayQueue.exactly(Array(data.tracks.prefix(8)))
        CatalogSheet(title: "Artwork & Cards") {
            Specimen(name: "Artwork", file: "Components/Artwork.swift", note: "image · track without artwork (gradient) · avatar · broken URL") {
                HStack(spacing: 16) {
                    Artwork(data.tracks[0], size: .mid).frame(width: 96, height: 96).clipShape(RoundedRectangle(cornerRadius: 8))
                    Artwork(data.noArtwork, size: .mid).frame(width: 96, height: 96).clipShape(RoundedRectangle(cornerRadius: 8))
                    Artwork(data.artists[1], size: .mid).frame(width: 96, height: 96).clipShape(Circle())
                    Artwork(url: URL(string: "file:///nonexistent.png")).frame(width: 96, height: 96).clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            Specimen(name: "TrackCard", file: "Components/Cards/Cards.swift") {
                Shelf {
                    TrackCard(track: data.tracks[0], player: model.player, queue: queue)
                    TrackCard(track: data.tracks[4], player: model.player, queue: queue)
                    TrackCard(track: data.lockedGoPlus, player: model.player, queue: queue)
                    TrackCard(track: data.noArtwork, player: model.player, queue: queue)
                }
            }
            Specimen(name: "PlaylistCard", file: "Components/Cards/Cards.swift") {
                Shelf {
                    PlaylistCard(playlist: data.album, model: model)
                    PlaylistCard(playlist: data.playlist, model: model)
                    PlaylistCard(playlist: data.station, model: model)
                    PlaylistCard(playlist: data.ownPrivate, model: model)
                }
            }
            Specimen(name: "WideSetCard", file: "Components/Cards/Cards.swift") {
                Shelf {
                    WideSetCard(playlist: data.mix, model: model)
                    WideSetCard(playlist: data.playlist, model: model)
                }
            }
            Specimen(name: "ArtistCircle", file: "Components/Cards/Cards.swift", note: "idle · hover") {
                Shelf {
                    ArtistCircle(artist: data.artists[0])
                    ArtistCircle(artist: data.artists[4], forceHover: true)
                    ArtistCircle(artist: data.artists[7])
                }
            }
            Specimen(name: "FeaturedMix", file: "Components/Cards/FeaturedMix.swift") {
                FeaturedMix(playlist: data.mix, eyebrow: "Made for Demo Listener", model: model)
            }
            Specimen(name: "LikeCard", file: "Components/Cards/LikeCard.swift", note: "own · repost") {
                VStack(spacing: 16) {
                    LikeCard(track: data.tracks[0], player: model.player, queue: queue)
                    LikeCard(track: data.tracks[4], player: model.player, queue: queue, reposter: data.artists[2])
                }
            }
            Specimen(name: "SetCard", file: "Components/Cards/SetCard.swift") {
                SetCard(playlist: data.album, model: model, reposter: data.artists[3])
            }
            Specimen(name: "MediaCard", file: "DesignSystem/Media/MediaCard.swift", note: "Frame of every card: idle · starting · playing") {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(0..<3, id: \.self) { state in
                        MediaCard(isBusy: state == 1, isPlaying: state == 2, play: {}) {
                            Artwork(url: URL(string: CatalogArt.cover(state + 5)))
                        } caption: {
                            CardCaption(title: ["Idle", "Starting", "Playing"][state], subtitle: "MediaCard")
                        }
                        .frame(width: 160)
                    }
                }
            }
        }
    }
}

private struct CatalogRows: View {
    let model: AppModel

    var body: some View {
        let tracks = Array(data.tracks.prefix(10))
        let queue = PlayQueue.exactly(tracks)
        CatalogSheet(title: "Rows", subtitle: "The sandbox plays the first track, so its row shows the current-track state.") {
            Specimen(name: "TrackRow", file: "Components/Rows/Rows.swift",
                     note: "playing · regular · long title · Go+ · blocked in region · no artwork") {
                VStack(spacing: 0) {
                    ForEach(Array([tracks[0], tracks[1], tracks[4], data.lockedGoPlus, data.lockedRegion, data.noArtwork].enumerated()),
                            id: \.offset) { index, track in
                        TrackRow(track: track, player: model.player, queue: queue, index: index + 1)
                    }
                }
            }
            Specimen(name: "ChartRow", file: "Components/Rows/CompactRows.swift") {
                VStack(spacing: 0) {
                    ForEach(Array(tracks.prefix(5).enumerated()), id: \.offset) { index, track in
                        ChartRow(rank: index + 1, track: track, player: model.player, queue: queue)
                    }
                }
                .frame(maxWidth: 420)
            }
            Specimen(name: "RecentPill", file: "Components/Rows/CompactRows.swift") {
                HStack {
                    RecentPill(track: tracks[2], player: model.player, queue: queue)
                    RecentPill(track: tracks[4], player: model.player, queue: queue)
                }
            }
            Specimen(name: "QueueItemView", file: "Player/QueuePanel.swift", note: "played · current · up next · dragging") {
                VStack(spacing: 0) {
                    QueueItemView(track: tracks[1], player: model.player, isCurrent: false, isPlayed: true, onJump: {})
                    QueueItemView(track: tracks[0], player: model.player, isCurrent: true, onJump: {})
                    QueueItemView(track: tracks[2], player: model.player, isCurrent: false, onJump: {})
                    QueueItemView(track: tracks[4], player: model.player, isCurrent: false, isDragging: true, onJump: {})
                }
                .frame(width: 320)
            }
            Specimen(name: "ActivityRow", file: "Features/Activity/ActivityPopover.swift", note: "new · read") {
                VStack(spacing: 0) {
                    ForEach(Array(data.activities.enumerated()), id: \.offset) { index, activity in
                        ActivityRow(activity: activity, isNew: index < 2)
                    }
                }
                .frame(width: 360)
            }
        }
    }
}

private struct CatalogBlocks: View {
    let model: AppModel

    var body: some View {
        CatalogSheet(title: "Page Blocks") {
            Specimen(name: "SectionHeader", file: "Components/Blocks/Shelf.swift") {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "More of what you like", subtitle: "Picked from your likes")
                    SectionHeader(title: "Recently played", size: 16)
                }
            }
            Specimen(name: "StatTiles", file: "Components/Blocks/StatTiles.swift") {
                VStack(alignment: .leading, spacing: 10) {
                    StatTiles.profile(data.artists[0]) {}
                    StatTiles.track(data.tracks[0], library: model.library)
                }
                .frame(maxWidth: 420)
            }
            Specimen(name: "VerifiedName", file: "Components/Blocks/VerifiedName.swift") {
                VStack(alignment: .leading, spacing: 8) {
                    VerifiedName(data.artists[0]).font(.title.bold())
                    VerifiedName(data.artists[4]).font(.headline)
                    VerifiedName(data.artists[2]).font(.headline)
                }
            }
            Specimen(name: "AvailabilityBadge · LockedTrackBanner", file: "Components/Blocks/AvailabilityBadge.swift",
                     usageKey: "AvailabilityBadge") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        AvailabilityBadge(track: data.lockedGoPlus)
                        AvailabilityBadge(track: data.lockedRegion)
                        Artwork(data.lockedGoPlus, size: .mid).frame(width: 96, height: 96)
                            .overlay(alignment: .bottomLeading) { AvailabilityBadge(track: data.lockedGoPlus, onArtwork: true).padding(6) }
                    }
                    LockedTrackBanner(track: data.lockedGoPlus)
                    LockedTrackBanner(track: data.lockedRegion)
                }
            }
            Specimen(name: "ArtistBio", file: "Components/Blocks/ArtistBio.swift") {
                ArtistBio(text: data.artists[0].description ?? "").frame(maxWidth: 420, alignment: .leading)
            }
            Specimen(name: "SocialLinks", file: "Components/Blocks/SocialLinks.swift") {
                SocialLinks(profiles: data.links).frame(maxWidth: 320, alignment: .leading)
            }
            Specimen(name: "RailBlock", file: "Components/Blocks/RailBlock.swift", note: "with FollowerFaces · with ArtistFanList · with RailArtistCard") {
                HStack(alignment: .top, spacing: 24) {
                    RailBlock(title: "Followers", action: "View all") {
                        FollowerFaces(followers: Array(data.artists.prefix(7)))
                    }
                    .frame(width: 300)
                    RailBlock(title: "Fans also like") {
                        ArtistFanList(artists: Array(data.artists.prefix(3)), library: model.library)
                    }
                    .frame(width: 300)
                    RailBlock(title: "Related") {
                        RailArtistCard(artist: data.artists[1], model: model)
                    }
                    .frame(width: 300)
                }
            }
            Specimen(name: "PostCard · PostByline", file: "Components/Cards/PostCard.swift", usageKey: "PostCard") {
                PostCard {
                    Artwork(data.tracks[4], size: .mid)
                } content: {
                    PostByline(author: data.tracks[4].user, name: data.tracks[4].user.username, reposter: data.artists[2])
                    Text(data.tracks[4].title).font(.headline)
                }
            }
        }
    }
}

private struct CatalogWaveforms: View {
    let model: AppModel

    var body: some View {
        let track = data.tracks[0]
        let waveform = waveformFor(track)
        CatalogSheet(title: "Waveform", subtitle: "Clicking a waveform in the sandbox seeks nowhere.") {
            Specimen(name: "WaveformView", file: "Components/WaveformView.swift", note: "at start · a third in · hover · empty (no data)") {
                VStack(spacing: 14) {
                    WaveformView(waveform: waveform).frame(height: 60)
                    WaveformView(waveform: waveform, playhead: .still(0.33)).frame(height: 60)
                    WaveformView(waveform: waveform, playhead: .still(0.33), hoverProgress: 0.6).frame(height: 60)
                    WaveformView(waveform: nil).frame(height: 60)
                }
            }
            Specimen(name: "WaveformStrip .card", file: "Components/WaveformStrip.swift", usageKey: "WaveformStrip") {
                WaveformStrip(track: track, playhead: .still(0.3), currentTime: 73, isCurrent: true,
                              comments: data.comments, onScrub: { _ in })
                    .frame(height: 70)
            }
            Specimen(name: "WaveformStrip .hero", note: "On the track page, over the artwork; with a comment preview", usageKey: "WaveformStrip") {
                WaveformStrip(track: track, playhead: .still(0.55), currentTime: 134, isCurrent: true,
                              comments: data.comments, style: .hero, previewComment: data.comments[5], onScrub: { _ in })
                    .frame(height: 110)
                    .padding(16)
                    .background { Artwork(track, size: .hero).blur(radius: 30).overlay(.black.opacity(0.35)) }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Specimen(name: "WaveformStrip .fullScreen", usageKey: "WaveformStrip") {
                WaveformStrip(track: track, playhead: .still(0.2), currentTime: 48, isCurrent: true, style: .fullScreen, onScrub: { _ in })
                    .frame(height: 80)
                    .padding(16)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private func waveformFor(_ track: SCTrack) -> Waveform? {
        let samples = (0..<1800).map { index -> Int in
            let t = Double(index)
            return Int(20 + 75 * abs(sin(t / 23) * cos(t / 211)))
        }
        let json = "{\"height\":100,\"samples\":[\(samples.map(String.init).joined(separator: ","))]}"
        return Waveform(data: Data(json.utf8))
    }
}

private struct CatalogPlayer: View {
    let model: AppModel
    @State private var volume = 0.7

    var body: some View {
        let track = data.tracks[0]
        CatalogSheet(title: "Player", subtitle: "The pill in its states; the live one is in Screens → Whole Window.") {
            Specimen(name: "PlayerPillContent", file: "Player/PlayerPill.swift",
                     note: "playing · paused + Go+ · scrubbing and volume · 1.25× speed and Chromecast · empty",
                     usageKey: "PlayerPill") {
                VStack(spacing: 14) {
                    pill(track, playing: true)
                    pill(data.lockedGoPlus, playing: false)
                    pill(data.tracks[4], playing: true, scrubbing: true)
                    pill(track, playing: true, speed: 1.25, cast: data.castDevices[0])
                    pill(nil, playing: false)
                }
                .frame(maxWidth: 820)
            }
            Specimen(name: "VolumeButton", file: "Player/PlayerPill.swift", note: "collapsed · expanded · on Chromecast") {
                HStack(spacing: 24) {
                    volume(nil, expanded: false)
                    volume(nil, expanded: true)
                    volume(data.castDevices[0], expanded: true)
                }
            }
            HStack(alignment: .top, spacing: 18) {
                Specimen(name: "SpeedBadge · SpeedPanel", file: "Player/SpeedControl.swift", usageKey: "SpeedPanel") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SpeedBadge(speed: 1, keepsPitch: true, isRevealed: true) {}
                            SpeedBadge(speed: 1.25, keepsPitch: true, isRevealed: false) {}
                            SpeedBadge(speed: 0.75, keepsPitch: false, isRevealed: false) {}
                        }
                        SpeedPanel(speed: 1.25, keepsPitch: true, onSpeed: { _ in }, onKeepsPitch: { _ in })
                        SpeedPanel(speed: 1, keepsPitch: true, onSpeed: { _ in }, onKeepsPitch: { _ in }, castingTo: "Living Room TV")
                    }
                }
                Specimen(name: "OutputPanel", file: "Player/OutputPicker.swift", note: "Mac speakers and discovered Chromecasts") {
                    OutputPanel(player: model.player, discovery: model.player.castDiscovery, dismiss: {})
                }
            }
            HStack(alignment: .top, spacing: 18) {
                Specimen(name: "QueuePanel", file: "Player/QueuePanel.swift") {
                    QueuePanel(player: model.player, onClose: {}, previewDrag: (id: data.tracks[3].id, y: 200))
                        .frame(width: 320, height: 520)
                }
                Specimen(name: "VinylRecord", file: "Player/VinylRecord.swift", note: "still · spinning") {
                    HStack(spacing: 18) {
                        VinylRecord(track: track).frame(width: 220, height: 220)
                        VinylRecord(track: data.tracks[4], rate: 1).frame(width: 220, height: 220)
                    }
                }
            }
        }
    }

    // The expanded slider grows leftwards out of the button, so each one gets room of its own.
    private func volume(_ device: CastDevice?, expanded: Bool) -> some View {
        VolumeButton(volume: $volume, device: device, forceExpanded: expanded)
            .buttonStyle(PlayerButtonStyle())
            .frame(width: 200, height: 44, alignment: .trailing)
            .padding(.horizontal, 12)
            .glassPanel(in: Capsule())
    }

    private func pill(_ track: SCTrack?, playing: Bool, scrubbing: Bool = false, speed: Float = 1,
                      cast: CastDevice? = nil) -> some View {
        PlayerPillContent(track: track, isPlaying: playing, currentTime: track == nil ? 0 : 78,
                          duration: Double(track?.duration ?? 0) / 1000,
                          isShuffled: scrubbing, repeatMode: scrubbing ? .one : .all, canPrevious: true, canNext: true,
                          volume: $volume, isLiked: playing, onToggle: {}, onSeek: { _ in },
                          isQueueVisible: .constant(false), forceScrubbing: scrubbing, forceVolumeExpanded: scrubbing,
                          speed: speed, castDevice: cast)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
    }
}

private struct CatalogBanners: View {
    let model: AppModel

    var body: some View {
        CatalogSheet(title: "Banners & Popovers") {
            Specimen(name: "PlaybackErrorBanner", file: "App/Shell/PlaybackErrorBanner.swift") {
                PlaybackErrorBanner(message: "This track isn't available in your country.") {}
            }
            Specimen(name: "CrashNoticeBanner", file: "App/Shell/PlaybackErrorBanner.swift") {
                CrashNoticeBanner(onReport: {}, onDismiss: {})
            }
            Specimen(name: "ActivityPopover", file: "Features/Activity/ActivityPopover.swift") {
                ActivityPopover(store: model.library.activity)
                    .fixedSize()
                    .background(.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}
#endif
