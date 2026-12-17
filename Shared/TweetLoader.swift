import CoreGraphics
import Foundation
import ImageIO

enum TweetError: LocalizedError {
    case noLink
    case unavailable(String)
    case offline
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noLink: "That isn't a link to a post"
        case .unavailable(let reason): reason
        case .offline: "Couldn't reach X"
        case .badResponse: "X sent something unexpected"
        }
    }
}

/// A post plus every picture it needs, ready to draw without waiting on the network.
struct LoadedTweet {
    let tweet: Tweet
    let images: [String: CGImage]
}

enum TweetLoader {
    static let maxPhotos = 4

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        // X ties a visitor to one version of its site by cookie, and one version has no post text in it.
        // Without cookies, every request gets a new chance at the version that does.
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        return URLSession(configuration: config)
    }()

    /// Finds the post id in an x.com or twitter.com link, or in text containing one.
    static func tweetID(in string: String) -> String? {
        let pattern = #/(?:^|[\s/.])(?:x|twitter)\.com/(?:i/web|\w+)/status(?:es)?/(\d+)/#.ignoresCase()
        return string.firstMatch(of: pattern).map { String($0.1) }
    }

    static func load(id: String) async throws -> LoadedTweet {
        let tweet = try await fetchTweet(id: id)
        async let images = fetchImages(tweet.imageURLs)
        var completed = await FullText.complete(tweet, session: session)
        if let quoted = completed.quotedTweet?.value, quoted.isTruncated {
            completed.quotedTweet = Box(await FullText.complete(quoted, session: session))
        }
        return LoadedTweet(tweet: completed, images: await images)
    }

    private static func fetchTweet(id: String) async throws -> Tweet {
        // The endpoint behind embedded posts on websites. It needs no login, and accepts any non-empty token.
        let url = URL(string: "https://cdn.syndication.twimg.com/tweet-result?id=\(id)&lang=en&token=a")!
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw TweetError.offline
        }
        if (response as? HTTPURLResponse)?.statusCode == 404 {
            throw TweetError.unavailable("This post doesn't exist or is private")
        }
        return try decode(data)
    }

    static func decode(_ data: Data) throws -> Tweet {
        struct Envelope: Decodable {
            let __typename: String?
            let tombstone: Tombstone?
            struct Tombstone: Decodable { let text: Body? }
            struct Body: Decodable { let text: String }
        }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
            throw TweetError.badResponse
        }
        guard envelope.__typename == "Tweet" else {
            let reason = envelope.tombstone?.text?.text.replacingOccurrences(of: " Learn more", with: "")
            throw TweetError.unavailable(reason ?? "This post isn't available")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode(Tweet.self, from: data)
        } catch {
            throw TweetError.badResponse
        }
    }

    private static func fetchImages(_ urls: Set<String>) async -> [String: CGImage] {
        await withTaskGroup(of: (String, CGImage?).self) { group in
            for url in urls {
                group.addTask { (url, await fetchImage(url)) }
            }
            var images: [String: CGImage] = [:]
            for await (url, image) in group { images[url] = image }
            return images
        }
    }

    private static func fetchImage(_ string: String) async -> CGImage? {
        guard let url = URL(string: string),
              let (data, _) = try? await session.data(from: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        // Share extensions have a tight memory limit, so never decode at full size.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1200,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

extension Tweet {
    var avatarURL: String? {
        user.profileImageUrlHttps?.replacingOccurrences(of: "_normal.", with: "_200x200.")
    }

    var shownMedia: [Media] { Array((mediaDetails ?? []).prefix(TweetLoader.maxPhotos)) }

    /// The link preview, which X shows only when the post has no media of its own.
    var shownCard: LinkCard? {
        guard shownMedia.isEmpty, quotedTweet == nil, card?.title != nil else { return nil }
        return card
    }

    var imageURLs: Set<String> {
        var urls = Set(shownMedia.map(\.sizedURL))
        if let avatarURL { urls.insert(avatarURL) }
        if let cardImage = shownCard?.imageURL { urls.insert(cardImage) }
        if let quotedTweet { urls.formUnion(quotedTweet.value.imageURLs) }
        return urls
    }
}

extension Tweet.Media {
    var sizedURL: String { mediaUrlHttps + "?name=medium" }
}
