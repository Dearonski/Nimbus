import Foundation

/// One page of a `linked_partitioning` collection of liked tracks.
nonisolated struct SCTrackLikesPage: Codable, Sendable {
    struct Item: Codable, Sendable {
        let track: SCTrack
        // Milliseconds since 1970; only History's pages carry it.
        var playedAt: Double?

        enum CodingKeys: String, CodingKey {
            case track
            case playedAt = "played_at"
        }
    }

    let collection: [Item]
    let nextHref: String?

    enum CodingKeys: String, CodingKey {
        case collection
        case nextHref = "next_href"
    }
}

/// One entry of `/users/{id}/likes`: a track or a set, the way the site's own likes column mixes
/// them. `SCTrackLikesPage` cannot stand in — it insists on a `track` and throws on a liked set.
nonisolated struct SCLikeItem: Decodable, Sendable, Identifiable {
    enum Content: Sendable {
        case track(SCTrack)
        case playlist(SCPlaylist)
    }

    let content: Content
    let createdAt: String?

    var id: String {
        switch content {
        case .track(let t): "t\(t.id)"
        case .playlist(let p): "p\(p.id)"
        }
    }

    private enum CodingKeys: String, CodingKey {
        case track, playlist
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
        if let track = try c.decodeIfPresent(SCTrack.self, forKey: .track) {
            content = .track(track)
        } else if let playlist = try c.decodeIfPresent(SCPlaylist.self, forKey: .playlist) {
            content = .playlist(playlist)
        } else {
            throw DecodingError.dataCorruptedError(forKey: .track, in: c,
                                                   debugDescription: "like has neither track nor playlist")
        }
    }
}

nonisolated struct SCLikesPage: Decodable, Sendable {
    let collection: [SCLikeItem]
    let nextHref: String?

    enum CodingKeys: String, CodingKey {
        case collection
        case nextHref = "next_href"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        nextHref = try c.decodeIfPresent(String.self, forKey: .nextHref)
        collection = try c.decode([SCFailable<SCLikeItem>].self, forKey: .collection).compactMap(\.value)
    }
}

/// `/me/library/all` aggregates likes/reposts/playlists; we keep the playlist-shaped items.
nonisolated struct SCLibraryPage: Decodable, Sendable {
    struct Item: Decodable, Sendable {
        let playlist: SCPlaylist?
        let systemPlaylist: SCPlaylist?

        enum CodingKeys: String, CodingKey {
            case playlist
            case systemPlaylist = "system_playlist"
        }

        var asPlaylist: SCPlaylist? { playlist ?? systemPlaylist }
    }

    let collection: [Item]
    let nextHref: String?

    enum CodingKeys: String, CodingKey {
        case collection
        case nextHref = "next_href"
    }
}

// A set or an artist the user played from, as History's "Recently played" lists them.
nonisolated enum RecentContext: Sendable, Identifiable {
    case playlist(SCPlaylist)
    case artist(SCUser)

    var id: String {
        switch self {
        case .playlist(let playlist): "p" + playlist.id
        case .artist(let user): "u\(user.id)"
        }
    }

    var urn: String? {
        switch self {
        case .playlist(let playlist): playlist.urn
        case .artist(let user): PlayContext.artist(id: user.id).urn
        }
    }
}

// `/me/play-history/contexts`: each entry carries the set, mix, station or artist itself.
nonisolated struct SCPlayContextPage: Decodable, Sendable {
    let contexts: [RecentContext]

    private struct Item: Decodable {
        let playlist: SCPlaylist?
        let systemPlaylist: SCPlaylist?
        let station: SCPlaylist?
        let user: SCUser?

        enum CodingKeys: String, CodingKey {
            case playlist, station, user
            case systemPlaylist = "system_playlist"
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            playlist = try? c.decodeIfPresent(SCPlaylist.self, forKey: .playlist)
            systemPlaylist = try? c.decodeIfPresent(SCPlaylist.self, forKey: .systemPlaylist)
            station = try? c.decodeIfPresent(SCPlaylist.self, forKey: .station)
            user = try? c.decodeIfPresent(SCUser.self, forKey: .user)
        }

        var context: RecentContext? {
            if let set = playlist ?? systemPlaylist ?? station { return .playlist(set) }
            return user.map(RecentContext.artist)
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        contexts = try c.decode([SCFailable<Item>].self, forKey: .collection).compactMap { $0.value?.context }
    }

    private enum CodingKeys: String, CodingKey { case collection }
}
