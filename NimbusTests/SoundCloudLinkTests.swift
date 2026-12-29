import Foundation
import Testing
@testable import Nimbus

struct SoundCloudLinkTests {
    @Test(arguments: [
        ("nimbus://soundcloud.com/artist/track", "https://soundcloud.com/artist/track"),
        ("NIMBUS://www.soundcloud.com/artist", "https://www.soundcloud.com/artist"),
        ("nimbus://on.soundcloud.com/AbC123", "https://on.soundcloud.com/AbC123"),
        ("nimbus://open?url=https%3A%2F%2Fsoundcloud.com%2Fartist%2Fsets%2Fone", "https://soundcloud.com/artist/sets/one"),
        ("nimbus://open?url=http://soundcloud.com/artist", "https://soundcloud.com/artist"),
        ("nimbus://user:pass@soundcloud.com:8080/artist", "https://soundcloud.com/artist")
    ])
    func appLinkBecomesTheWebAddress(link: String, expected: String) throws {
        let url = try #require(URL(string: link))
        #expect(SoundCloudLink.url(fromAppLink: url)?.absoluteString == expected)
    }

    @Test(arguments: [
        "nimbus://example.com/artist/track",
        "nimbus://soundcloud.com.example.com/artist",
        "nimbus://soundcloud.com@example.com/artist",
        "nimbus://soundcloud.com",
        "nimbus://soundcloud.com/",
        "nimbus://open",
        "nimbus://open?url=",
        "nimbus://open?url=file%3A%2F%2Fsoundcloud.com%2Fartist",
        "nimbus://open?url=nimbus%3A%2F%2Fopen%3Furl%3Dhttps%3A%2F%2Fsoundcloud.com%2Fartist",
        "https://soundcloud.com/artist/track"
    ])
    func anythingElseIsRefused(link: String) throws {
        let url = try #require(URL(string: link))
        #expect(SoundCloudLink.url(fromAppLink: url) == nil)
    }
}
