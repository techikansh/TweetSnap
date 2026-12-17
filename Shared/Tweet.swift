import Foundation

/// A post as returned by X's public embed endpoint. Only the fields the card draws.
struct Tweet: Decodable {
    let idStr: String
    var text: String
    let createdAt: String
    let user: User
    var displayTextRange: [Int]?
    var entities: Entities?
    let mediaDetails: [Media]?
    let favoriteCount: Int?
    let conversationCount: Int?
    let inReplyToScreenName: String?
    var noteTweet: NoteTweet?
    let birdwatchPivot: CommunityNote?
    let card: LinkCard?
    var quotedTweet: Box<Tweet>?

    struct User: Decodable {
        let name: String
        let screenName: String
        let profileImageUrlHttps: String?
        let isBlueVerified: Bool?
        let verifiedType: String?
    }

    struct Entities: Decodable {
        let urls: [Link]?
        let media: [Link]?
    }

    struct Link: Decodable {
        let url: String
        let displayUrl: String?
        let expandedUrl: String?
    }

    struct Media: Decodable {
        let type: String
        let mediaUrlHttps: String
        let videoInfo: VideoInfo?

        struct VideoInfo: Decodable {
            let durationMillis: Int?
        }
    }

    /// Present only on long posts. X sends an id here, never the full text.
    struct NoteTweet: Decodable {
        let id: String?
    }

    struct CommunityNote: Decodable {
        let title: String?
        let subtitle: Body?

        struct Body: Decodable {
            let text: String
        }
    }

    struct LinkCard: Decodable {
        let bindingValues: Values?

        struct Values: Decodable {
            let title: Value?
            let domain: Value?
            let photoImageFullSizeLarge: Value?
            let thumbnailImageLarge: Value?
        }

        struct Value: Decodable {
            let stringValue: String?
            let imageValue: ImageValue?
        }

        struct ImageValue: Decodable {
            let url: String
        }

        var title: String? { bindingValues?.title?.stringValue }
        var domain: String? { bindingValues?.domain?.stringValue }
        var imageURL: String? {
            (bindingValues?.photoImageFullSizeLarge ?? bindingValues?.thumbnailImageLarge)?.imageValue?.url
        }
    }

    var isTruncated: Bool { noteTweet != nil }
    var permalink: String { "x.com/\(user.screenName)/status/\(idStr)" }

    var date: Date? {
        try? Date(createdAt, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }

    /// The raw text without the leading mentions X hides on replies.
    var visibleText: String {
        guard let start = displayTextRange?.first, start > 0 else { return text }
        return String(String.UnicodeScalarView(text.unicodeScalars.dropFirst(start)))
    }

    /// The text as X displays it: no leading reply mentions, no media links, readable URLs.
    var displayText: String {
        var result = visibleText
        for media in entities?.media ?? [] {
            result = result.replacingOccurrences(of: media.url, with: "")
        }
        for link in entities?.urls ?? [] {
            let pointsToQuote = quotedTweet.map { link.expandedUrl?.contains($0.value.idStr) == true } ?? false
            result = result.replacingOccurrences(of: link.url, with: pointsToQuote ? "" : link.displayUrl ?? link.url)
        }
        return result.decodingHTMLEntities.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Lets a struct contain an optional value of its own type.
final class Box<Value: Decodable>: Decodable {
    let value: Value
    init(_ value: Value) { self.value = value }
    init(from decoder: Decoder) throws { value = try Value(from: decoder) }
}

extension String {
    /// X escapes only these in post text. `&amp;` goes last so `&amp;lt;` stays `&lt;`.
    var decodingHTMLEntities: String {
        [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&amp;", "&")]
            .reduce(self) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
}
