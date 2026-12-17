import Foundation

/// The embed endpoint cuts long posts at about 280 characters. X's public page for a post has all of it,
/// in a heading that reads `Name on X: "the whole post"`.
enum FullText {
    /// More than this can't be drawn at a size anyone, or any AI, could read.
    static let maxLength = 6000

    /// Returns the post with its complete text, or unchanged if the page doesn't clearly contain it.
    static func complete(_ tweet: Tweet, session: URLSession) async -> Tweet {
        guard tweet.isTruncated else { return tweet }
        var request = URLRequest(url: URL(string: "https://x.com/i/status/\(tweet.idStr)")!)
        request.setValue("en", forHTTPHeaderField: "Accept-Language")

        // About one request in five gets a page with no content. Asking again works.
        for _ in 0..<5 where !Task.isCancelled {
            guard let (data, _) = try? await session.data(for: request) else { return tweet }
            if let completed = apply(page: String(decoding: data, as: UTF8.self), to: tweet) { return completed }
        }
        return tweet
    }

    static func apply(page: String, to tweet: Tweet) -> Tweet? {
        guard let heading = page.firstMatch(of: #/<h1 class="sr-only">([^<]*)</h1>/#) else { return nil }
        let text = String(heading.1).decodingHTMLEntities

        // Only trust the heading if it contains the beginning we already have.
        let known = tweet.visibleText.decodingHTMLEntities
        guard let start = text.range(of: String(known.prefix(60)))?.lowerBound else { return nil }
        var full = String(text[start...])
        if let last = full.last, "\"”“".contains(last) { full.removeLast() }
        guard full.count >= known.count - 30 else { return nil }

        var result = tweet
        result.displayTextRange = nil
        result.entities = Tweet.Entities(
            urls: (tweet.entities?.urls ?? []) + links(in: page),
            media: tweet.entities?.media
        )
        if full.count > maxLength {
            full = String(full.prefix(maxLength))
        } else {
            result.noteTweet = nil
        }
        // `displayText` decodes entities again, so a literal "&" has to be escaped for it.
        result.text = full.replacingOccurrences(of: "&", with: "&amp;")
        return result
    }

    /// Readable versions of the t.co links, from the data embedded in the page.
    private static func links(in page: String) -> [Tweet.Link] {
        let pattern = #/"display_url":"([^"]+)","expanded_url":"([^"]*)","indices":\[[^\]]*\],"url":"(https://t\.co/\w+)"/#
        var seen = Set<String>()
        return page.replacingOccurrences(of: "\\", with: "").matches(of: pattern).compactMap { match in
            let url = String(match.3)
            guard seen.insert(url).inserted else { return nil }
            return Tweet.Link(url: url, displayUrl: String(match.1), expandedUrl: String(match.2))
        }
    }
}
