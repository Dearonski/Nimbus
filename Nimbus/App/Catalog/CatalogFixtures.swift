#if DEBUG
import Foundation
import Network

enum Fixture {
    typealias JSON = [String: Any]

    static func decode<T: Decodable>(_ object: Any, as _: T.Type = T.self) -> T {
        try! JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: object))
    }

    static func date(daysAgo days: Double) -> String {
        ISO8601DateFormatter().string(from: Date.now.addingTimeInterval(-days * 86_400))
    }

    static let waveURL = "catalog://wave/"

    static func seedWaveform(_ id: Int) {
        let samples = (0..<420).map { index -> Int in
            let t = Double(index + id * 17)
            return Int(max(6, min(99, 42 + 40 * abs(sin(t / (7 + Double(id % 5)))) * (0.5 + 0.5 * cos(t / 33)))))
        }
        WaveformLoader.seedCache(waveURL + "\(id)",
                                 json: "{\"height\":100,\"samples\":[\(samples.map(String.init).joined(separator: ","))]}")
    }

    static func userJSON(_ id: Int, _ name: String, followers: Int = 1_240, tracks: Int = 18, city: String? = nil,
                         verified: Bool = false, pro: Bool = false, bio: String? = nil, banner: Int? = nil,
                         art: Int? = nil) -> JSON {
        var json: JSON = ["id": id, "username": name, "followers_count": followers, "followings_count": followers / 40 + 3,
                          "track_count": tracks, "likes_count": tracks * 9, "verified": verified,
                          "permalink_url": "https://soundcloud.com/catalog-\(id)",
                          "badges": ["pro_unlimited": pro]]
        if let art { json["avatar_url"] = CatalogArt.avatar(art) }
        if let city { json["city"] = city; json["country_code"] = "RU" }
        if let bio { json["description"] = bio }
        if let banner { json["visuals"] = ["visuals": [["visual_url": CatalogArt.banner(banner)]]] }
        return json
    }

    static func trackJSON(_ id: Int, _ title: String, by user: JSON, seconds: Int = 214, art: Int? = nil,
                          plays: Int = 48_210, likes: Int = 1_904, comments: Int = 0, reposts: Int = 120,
                          genre: String? = "Electronic", album: String? = nil, policy: String = "ALLOW",
                          daysAgo: Double = 12, tags: String? = nil, description: String? = nil) -> JSON {
        seedWaveform(id)
        var json: JSON = ["id": id, "title": title, "duration": seconds * 1000, "permalink_url": "https://soundcloud.com/t/\(id)",
                          "user": user, "media": ["transcodings": []], "track_authorization": "",
                          "playback_count": plays, "likes_count": likes, "comment_count": comments, "reposts_count": reposts,
                          "waveform_url": waveURL + "\(id)", "created_at": date(daysAgo: daysAgo), "policy": policy]
        if let art { json["artwork_url"] = CatalogArt.cover(art) }
        if let genre { json["genre"] = genre }
        if let album { json["publisher_metadata"] = ["album_title": album] }
        if let tags { json["tag_list"] = tags }
        if let description { json["description"] = description }
        return json
    }

    static func playlistJSON(_ id: Any, _ title: String, by user: JSON?, tracks: [JSON], art: Int? = nil,
                             album: Bool = false, setType: String? = nil, kind: String = "playlist",
                             type: String? = nil, description: String? = nil, likes: Int = 3_120,
                             isPrivate: Bool = false, madeFor: JSON? = nil, daysAgo: Double = 40) -> JSON {
        var json: JSON = ["id": id, "title": title, "kind": kind, "tracks": tracks, "track_count": tracks.count,
                          "is_album": album, "likes_count": likes, "reposts_count": likes / 9,
                          "duration": tracks.reduce(0) { $0 + ($1["duration"] as? Int ?? 0) },
                          "created_at": date(daysAgo: daysAgo), "permalink_url": "https://soundcloud.com/sets/\(id)",
                          "sharing": isPrivate ? "private" : "public"]
        if let user { json["user"] = user }
        if let art { json["artwork_url"] = CatalogArt.cover(art) }
        if let setType { json["set_type"] = setType; json["release_date"] = date(daysAgo: daysAgo) }
        if let type { json["playlist_type"] = type }
        if let description { json["description"] = description }
        if let madeFor { json["made_for"] = madeFor }
        return json
    }

    static func commentJSON(_ index: Int, by user: JSON, _ body: String, at seconds: Int, likes: Int = 0,
                            replies: Int = 0, liked: Bool = false) -> JSON {
        var json: JSON = ["urn": "soundcloud:comments:\(9_000 + index)", "body": body, "trackTime": seconds * 1000,
                          "createdAt": date(daysAgo: Double(index) * 0.7), "user": user,
                          "reactions": ["reactionCounts": [["count": likes]]], "replies": ["total": replies]]
        if liked { json["reactions"] = ["userReaction": "like", "reactionCounts": [["count": likes]]] }
        return json
    }
}

struct CatalogData {
    let me: SCUser
    let artists: [SCUser]
    // Enough people to scroll a page, as a real list of them does.
    let crowd: [SCUser]
    let tracks: [SCTrack]
    // The Empty variant's copies: a count of six over an empty comment list reads as a bug.
    let uncommentedTracks: [SCTrack]
    let album: SCPlaylist
    let playlist: SCPlaylist
    let ep: SCPlaylist
    let station: SCPlaylist
    let mix: SCPlaylist
    let ownPrivate: SCPlaylist
    let chart: SCPlaylist
    let emptyChart: SCPlaylist
    // The library's other sets, so Playlists has both kinds to scope and enough to fill a grid.
    let morePlaylists: [SCPlaylist]
    let selections: [SCMixedSelection]
    let stream: [SCStreamItem]
    let likeItems: [SCLikeItem]
    let comments: [SCComment]
    let userComments: [SCUserComment]
    let activities: [SCActivity]
    let links: [SCWebProfile]
    let fans: SCTopFans
    let castDevices: [CastDevice]

    var lockedGoPlus: SCTrack { tracks.first { $0.availability == .subscription }! }
    var lockedRegion: SCTrack { tracks.first { $0.availability == .region }! }
    var noArtwork: SCTrack { tracks.first { $0.artworkURL == nil }! }

    static let shared = CatalogData()

    private init() {
        typealias F = Fixture
        let meJSON = F.userJSON(199, "Demo Listener", followers: 214, tracks: 3, city: "Berlin",
                                bio: "I listen to everything. Building playlists for late-night drives.", art: 23)
        let artistJSON: [Fixture.JSON] = [
            F.userJSON(101, "North Light", followers: 72_855, tracks: 108, city: "Tromsø", verified: true, pro: true,
                       bio: "Electronica from the edge of the map. We record everything in one room by the sea.\n\nBooking: north@example.com",
                       banner: 0, art: 0),
            F.userJSON(102, "Aurora Lane", followers: 412_090, tracks: 64, city: "Reykjavík", verified: true, banner: 1, art: 1),
            F.userJSON(103, "Kodama", followers: 9_310, tracks: 41, art: 2),
            F.userJSON(104, "Night Tram", followers: 3_402, tracks: 22, city: "Lisbon", art: 3),
            F.userJSON(105, "Mira Vale", followers: 1_204_551, tracks: 87, verified: true, pro: true, banner: 2, art: 4),
            F.userJSON(106, "Tidepool", followers: 640, tracks: 9, art: 5),
            F.userJSON(107, "Swallowtail", followers: 28_116, tracks: 35, art: 6),
            F.userJSON(108, "Hollow Coast with a Considerably Longer Name", followers: 15_007, tracks: 12, banner: 3),
        ]
        let a = artistJSON
        let trackJSON: [Fixture.JSON] = [
            F.trackJSON(1, "Polar Night", by: a[0], seconds: 243, art: 0, plays: 1_254_199, likes: 24_921, comments: 6,
                        reposts: 3_204, album: "Polar Night", daysAgo: 3, tags: "ambient \"north sea\" winter",
                        description: "Recorded in a single February night. A synth, the sea and a little patience."),
            F.trackJSON(2, "Glass Harbour", by: a[1], seconds: 258, art: 1, plays: 301_552, likes: 4_668, comments: 4),
            F.trackJSON(3, "Lanterns", by: a[2], seconds: 337, art: 2, plays: 8_204, likes: 612, comments: 2, genre: "Ambient"),
            F.trackJSON(4, "Last Carriage", by: a[3], seconds: 196, art: 3, plays: 512, likes: 43, genre: "Indie"),
            F.trackJSON(5, "Satellites Over the Quiet Part of Town (Extended Night Version)", by: a[4], seconds: 412,
                        art: 4, plays: 9_801_234, likes: 210_400, comments: 12, genre: "Pop"),
            F.trackJSON(6, "Shallows", by: a[5], seconds: 181, art: 5, plays: 902, likes: 18, genre: "House"),
            F.trackJSON(7, "Spring in the Wires", by: a[6], seconds: 224, art: 6, plays: 44_100, likes: 3_002, comments: 1),
            F.trackJSON(8, "Undertow", by: a[7], seconds: 299, plays: 15_440, likes: 870, genre: "Rock"),
            F.trackJSON(9, "Go+ Exclusive Cut", by: a[4], seconds: 230, art: 7, plays: 120_300, policy: "SNIP"),
            F.trackJSON(10, "Not In Your Country", by: a[1], seconds: 205, art: 8, plays: 70_210, policy: "BLOCK"),
            F.trackJSON(11, "North Wind", by: a[0], seconds: 268, art: 9, plays: 342_000, likes: 9_100,
                        album: "Polar Night"),
            F.trackJSON(12, "Low Tide", by: a[5], seconds: 175, art: 10, plays: 3_340),
            F.trackJSON(13, "Copper Sky", by: a[2], seconds: 311, art: 11, plays: 61_220, likes: 2_310),
            F.trackJSON(14, "City Lights", by: a[3], seconds: 202, art: 12, plays: 7_801),
            F.trackJSON(15, "Paper Moons", by: a[4], seconds: 233, art: 13, plays: 2_870_000, likes: 81_000),
            F.trackJSON(16, "Drizzle", by: a[6], seconds: 188, art: 14, plays: 12_300),
            F.trackJSON(17, "Dune Sea", by: a[1], seconds: 276, art: 15, plays: 188_000, likes: 7_700),
            F.trackJSON(18, "Silence", by: a[0], seconds: 360, art: 16, plays: 54_000, album: "Polar Night"),
        ]
        let t = trackJSON
        me = F.decode(meJSON)
        artists = artistJSON.map { F.decode($0) }
        crowd = artistJSON.map { F.decode($0) } + (0..<52).map { index in
            F.decode(F.userJSON(2_000 + index, "\(["Quiet", "Amber", "Paper", "Low"][index % 4]) \(["Harbour", "Signal", "Orchard", "Relay", "Meadow"][index % 5])",
                                followers: 180 + index * 731, art: index % 8))
        }
        tracks = trackJSON.map { F.decode($0) }
        uncommentedTracks = trackJSON.map { F.decode($0.merging(["comment_count": 0]) { $1 }) }

        let albumJSON = F.playlistJSON(501, "Polar Night", by: a[0], tracks: [t[0], t[10], t[17], t[2], t[12]], art: 0,
                                       album: true, setType: "album",
                                       description: "The second album. Five tracks about a long winter.", likes: 12_400)
        let playlistJSON = F.playlistJSON(502, "Late Night Drive", by: a[1], tracks: [t[1], t[4], t[6], t[14], t[16], t[3]],
                                          art: 17, description: "For the road after midnight.")
        let epJSON = F.playlistJSON(503, "Tidal", by: a[5], tracks: [t[5], t[11]], art: 5, album: true, setType: "ep", likes: 88)
        let stationJSON = F.playlistJSON(504, "Based on Kodama", by: a[2], tracks: [t[2], t[12], t[5]], art: 2,
                                         type: "ARTIST_STATION")
        let mixJSON = F.playlistJSON("soundcloud:system-playlists:catalog-daily", "Daily Drops", by: nil,
                                     tracks: [t[4], t[1], t[13], t[6], t[15]], art: 18, kind: "system-playlist",
                                     description: "Fresh tracks from the artists you listen to", madeFor: meJSON, daysAgo: 0)
        let privateJSON = F.playlistJSON(505, "Drafts", by: meJSON, tracks: [t[3], t[7]], isPrivate: true)
        let chartJSON = F.playlistJSON("soundcloud:system-playlists:trending-by-genre:electronic", "Electronic",
                                       by: nil, tracks: Array(t[10...17]), art: 19, kind: "system-playlist")
        album = F.decode(albumJSON)
        playlist = F.decode(playlistJSON)
        ep = F.decode(epJSON)
        station = F.decode(stationJSON)
        mix = F.decode(mixJSON)
        ownPrivate = F.decode(privateJSON)
        chart = F.decode(chartJSON)
        emptyChart = F.decode(chartJSON.merging(["tracks": [Fixture.JSON](), "track_count": 0]) { $1 })
        morePlaylists = [
            F.playlistJSON(701, "Road Trip 2026", by: meJSON, tracks: Array(t[0...5]), art: 21, daysAgo: 4),
            F.playlistJSON(702, "Warm Static", by: a[4], tracks: Array(t[6...12]), art: 22, daysAgo: 9),
            F.playlistJSON(703, "Tram Recordings", by: a[3], tracks: [t[3], t[13]], art: 20, daysAgo: 16),
            F.playlistJSON(704, "Gym", by: meJSON, tracks: Array(t[10...17]), art: 23, isPrivate: true, daysAgo: 30),
        ].map { F.decode($0) }

        func kinded(_ json: Fixture.JSON, _ kind: String) -> Fixture.JSON { json.merging(["kind": kind]) { $1 } }
        let curated = (0..<6).map { index in
            F.playlistJSON(600 + index, ["Morning Static", "Coffee & Rain", "Deep Focus", "Evening City", "Coastline",
                                         "Noughties"][index], by: a[index % a.count], tracks: [t[index], t[index + 6]],
                           art: 20 + index % 4, likes: 900 * (index + 1))
        }
        selections = [
            F.decode(["urn": "catalog:selection:1", "title": "More of what you like",
                      "description": "Picked from your likes",
                      "items": ["collection": [mixJSON, albumJSON, playlistJSON, epJSON, curated[0]]]]),
            F.decode(["urn": "catalog:selection:2", "title": "Artists to watch out for",
                      "items": ["collection": a.map { kinded($0, "user") }]]),
            F.decode(["urn": "catalog:selection:3", "title": "Curated by SoundCloud",
                      "description": "Playlists from the editors", "items": ["collection": Array(curated[1...5])]]),
            F.decode(["urn": "catalog:selection:4", "title": "Fresh pressings",
                      "items": ["collection": [stationJSON, albumJSON, curated[2], curated[4]]]]),
        ]

        let streamJSON: [Fixture.JSON] = [
            ["type": "track", "user": a[0], "track": t[0], "created_at": F.date(daysAgo: 0.1)],
            ["type": "track-repost", "user": a[2], "track": t[4], "created_at": F.date(daysAgo: 0.4)],
            ["type": "playlist", "user": a[0], "playlist": albumJSON, "created_at": F.date(daysAgo: 1)],
            ["type": "track", "user": a[6], "track": t[6], "created_at": F.date(daysAgo: 2)],
            ["type": "playlist-repost", "user": a[3], "playlist": playlistJSON, "created_at": F.date(daysAgo: 3)],
            ["type": "track", "user": a[4], "track": t[8], "created_at": F.date(daysAgo: 4)],
            ["type": "track", "user": a[1], "track": t[9], "created_at": F.date(daysAgo: 5)],
            ["type": "track", "user": a[7], "track": t[7], "created_at": F.date(daysAgo: 6)],
        ]
        stream = streamJSON.map { F.decode($0) }
        let likedTracks = [t[1], t[4], t[12]].map { F.decode(["track": $0, "created_at": F.date(daysAgo: 2)], as: SCLikeItem.self) }
        likeItems = likedTracks + [F.decode(["playlist": playlistJSON, "created_at": F.date(daysAgo: 6)], as: SCLikeItem.self)]

        let commenters = [a[3], a[6], a[2], meJSON, a[5], a[7]]
        let bodies = ["legend", "track of the year, seriously", "chills at 1:20", "Third listen in a row 🔥",
                      "where can I find the stems?", "That moment when the bass comes in and everything around goes still. Thank you."]
        comments = bodies.indices.map { index in
            F.decode(F.commentJSON(index, by: commenters[index], bodies[index], at: [12, 80, 80, 140, 190, 230][index],
                                   likes: [3, 0, 12, 1, 0, 41][index], replies: index == 2 ? 2 : 0, liked: index == 5))
        }
        userComments = [(t[1], "Sounds like winter"), (t[4], "That chorus!"), (t[6], "Saved it to a playlist")].enumerated().map { index, pair in
            F.decode(["id": 7_000 + index, "body": pair.1, "created_at": F.date(daysAgo: Double(index + 1)),
                      "timestamp": 61_000, "track": pair.0], as: SCUserComment.self)
        }
        let activityJSON: [Fixture.JSON] = [
            ["uuid": "a1", "type": "track-like", "created_at": F.date(daysAgo: 0.02), "user": a[1], "track": t[0]],
            ["uuid": "a2", "type": "affiliation", "created_at": F.date(daysAgo: 0.3), "user": a[4]],
            ["uuid": "a3", "type": "comment", "created_at": F.date(daysAgo: 0.9), "user": a[6],
             "comment": ["id": 1, "body": "This turned out beautiful", "timestamp": 30_000, "track": t[0]]],
            ["uuid": "a4", "type": "track-repost", "created_at": F.date(daysAgo: 3), "user": a[2], "track": t[10]],
            ["uuid": "a5", "type": "playlist-like", "created_at": F.date(daysAgo: 6), "user": a[5], "playlist": privateJSON],
        ]
        activities = activityJSON.map { F.decode($0) }
        links = [
            ["network": "instagram", "url": "https://instagram.com/catalog", "username": "northlight"],
            ["network": "youtube", "url": "https://youtube.com/@catalog", "title": "YouTube"],
            ["network": "personal", "url": "https://example.com", "title": "Official site"],
        ].map { F.decode($0) }
        fans = SCTopFans(firstPeriodDays: 7,
                         allTime: [(3, 412), (6, 288), (2, 101), (5, 64), (7, 12)].map { SCTopFans.Fan(user: F.decode(a[$0.0]), plays: $0.1) },
                         firstPeriod: [(6, 31), (3, 20), (5, 4)].map { SCTopFans.Fan(user: F.decode(a[$0.0]), plays: $0.1) })
        let endpoint = NWEndpoint.hostPort(host: "192.0.2.10", port: 8009)
        castDevices = [
            CastDevice(id: "tv", name: "Living Room TV", model: "Chromecast", endpoint: endpoint),
            CastDevice(id: "mini", name: "Kitchen", model: "Google Nest Mini", endpoint: endpoint),
        ]
    }

    func related(to track: SCTrack) -> [SCTrack] { tracks.filter { $0.id != track.id }.prefix(6).map(\.self) }
}

enum CatalogVariant: String, CaseIterable, Identifiable {
    case data = "Data"
    case loading = "Loading"
    case empty = "Empty"
    case failure = "Error"

    var id: Self { self }
}

@MainActor
final class CatalogModels {
    let data = CatalogModels.make(.data)
    let loading = CatalogModels.make(.loading)
    let empty = CatalogModels.make(.empty)
    let failure = CatalogModels.make(.failure)

    private(set) lazy var shells: [CatalogVariant: ShellState] = [
        .data: ShellState(model: data), .loading: ShellState(model: loading),
        .empty: ShellState(model: empty), .failure: ShellState(model: failure),
    ]

    func model(_ variant: CatalogVariant) -> AppModel {
        switch variant {
        case .data: data
        case .loading: loading
        case .empty: empty
        case .failure: failure
        }
    }

    private static func make(_ variant: CatalogVariant) -> AppModel {
        let model = AppModel(connection: variant == .loading ? .silent : .lost)
        let data = CatalogData.shared
        let library = model.library
        switch variant {
        case .loading, .failure:
            break
        case .empty:
            library.likes.seedForPreview([])
            library.history.seedForPreview([])
            library.stream.seedForPreview([])
            library.playlistList.seedForPreview([])
            library.selectionList.seedForPreview([])
            library.followingList.seedForPreview([])
            library.trendingList.seedForPreview([])
            library.activity.seedForPreview([], seenUntil: nil)
            library.seedForPreview(me: data.me)
            library.search.seedForPreview(tracks: [], users: [], albums: [], playlists: [])
            for genre in SCGenre.charts { library.genreCharts.seedForPreview(data.emptyChart, for: genre) }
        case .data:
            let tracks = data.tracks
            library.likes.seedForPreview(Array(tracks.prefix(12)))
            library.likedTracks.seed(tracks.prefix(12).map(\.id))
            library.history.seedForPreview(Array(tracks[0...9]))
            let hoursAgo: [Double] = [0.03, 0.25, 1, 3, 26, 30, 70, 120, 400, 900]
            library.seedHistoryForPreview(
                playedAt: Dictionary(uniqueKeysWithValues: zip(tracks[0...9].map(\.id),
                                                               hoursAgo.map { Date.now.addingTimeInterval(-$0 * 3_600) })),
                contexts: [.playlist(data.album), .artist(data.artists[4]), .playlist(data.mix), .playlist(data.station),
                           .artist(data.artists[2]), .playlist(data.playlist), .playlist(data.ep)])
            library.stream.seedForPreview(data.stream)
            library.playlistList.seedForPreview([data.ownPrivate, data.mix, data.playlist, data.album, data.ep, data.station]
                                                + data.morePlaylists)
            library.likedPlaylists.seed([501, 502] + data.morePlaylists.compactMap { Int($0.id) })
            library.selectionList.seedForPreview(data.selections)
            library.followingList.seedForPreview(data.crowd)
            library.followed.seed(data.artists.prefix(5).map(\.id))
            library.trendingList.seedForPreview(Array(tracks[10...17]))
            library.activity.seedForPreview(data.activities, seenUntil: Date.now.addingTimeInterval(-86_400))
            library.seedForPreview(me: data.me)
            for (index, genre) in SCGenre.charts.enumerated() {
                library.genreCharts.seedForPreview(data.chart, for: genre, covers: [CatalogArt.cover(index)])
            }
            for track in tracks where (track.commentCount ?? 0) > 0 {
                WaveformCommentsLoader.seedCache(track.urn, data.comments)
                WaveformCommentsLoader.seedCache(track.urn, data.comments, first: 100)
            }
            model.player.seedForPreview(tracks, at: 0, pending: 0)
            model.player.castDiscovery.seedForPreview(data.castDevices)
            ["glass harbour", "mira vale", "ambient winter", "late night drive"].reversed().forEach(model.searchControls.remember)
        }
        return model
    }

    // Page models are dropped and made again each time a page is shown, so a page keeps no state from the last visit.
    func preparePages(for variant: CatalogVariant) {
        let model = model(variant)
        let data = CatalogData.shared
        model.pages.removeAll()
        guard variant == .data || variant == .empty else { return }
        let isData = variant == .data
        let api = model.api

        for (track, uncommented) in zip(data.tracks.prefix(2), data.uncommentedTracks) {
            _ = model.pages.model(for: .track(track.id)) {
                let page = TrackPageModel(track: isData ? track : uncommented, api: api)
                if isData {
                    page.seedForPreview(comments: data.comments, fans: data.fans, related: data.related(to: track),
                                        albums: [data.album], playlists: [data.playlist, data.mix], author: data.artists[0])
                } else {
                    page.seedForPreview(author: track.user)
                }
                return page
            }
        }
        for playlist in [data.album, data.playlist, data.ep, data.station, data.mix, data.ownPrivate,
                         isData ? data.chart : data.emptyChart] {
            _ = model.pages.model(for: .playlist(playlist.id)) {
                let page = PlaylistPageModel(playlist: playlist, api: api, library: model.library)
                page.seedForPreview(tracks: isData ? playlist.hydratedTracks : [], likers: isData ? Array(data.artists.prefix(6)) : [],
                                    reposters: isData ? Array(data.artists.suffix(3)) : [], author: playlist.user)
                return page
            }
        }
        for (user, isMe) in [(data.artists[0], false), (data.artists[7], false), (data.me, true)] {
            _ = model.pages.model(for: .artist(user.id, isMe: isMe)) {
                let page = ArtistPageModel(user: user, isMe: isMe, api: api)
                let own = data.tracks.filter { $0.user.id == user.id }
                page.seedForPreview(profile: user,
                                    all: isData ? data.stream.filter { $0.reposter == nil } : [],
                                    tracks: isData ? (own.isEmpty ? Array(data.tracks.prefix(4)) : own) : [],
                                    popular: isData ? Array(data.tracks.prefix(5)) : [],
                                    albums: isData ? [data.album, data.ep] : [],
                                    playlists: isData ? [data.playlist] : [],
                                    reposts: isData ? data.stream.filter { $0.reposter != nil } : [],
                                    likes: isData ? data.likeItems : [],
                                    related: isData ? Array(data.artists.dropFirst().prefix(5)) : [],
                                    followers: isData ? Array(data.artists.prefix(8)) : [],
                                    comments: isData ? data.userComments : [],
                                    links: isData ? data.links : [])
                return page
            }
        }
        let owner = data.artists[0]
        for list in [ProfileList.followers(owner), .following(owner), .likes(owner)] {
            guard let key = PageModelKey(page: AnyHashable(list)) else { continue }
            _ = model.pages.model(for: key) {
                let page = ProfileListModel(list: list, api: api)
                page.users?.seedForPreview(isData ? data.crowd : [])
                page.likes?.seedForPreview(isData ? data.likeItems : [])
                return page
            }
        }
    }

    func prepareSearch(_ variant: CatalogVariant, query: String) {
        let model = model(variant)
        model.searchControls.query = query
        let data = CatalogData.shared
        switch variant {
        case .data:
            model.library.search.seedForPreview(tracks: Array(data.tracks.prefix(8)), users: Array(data.artists.prefix(6)),
                                                albums: [data.album, data.ep], playlists: [data.playlist, data.station],
                                                local: [data.tracks[11]])
        case .empty:
            model.library.search.seedForPreview(tracks: [], users: [], albums: [], playlists: [])
        case .loading, .failure:
            if !query.isEmpty { model.library.search.run(query) }
        }
    }
}
#endif
