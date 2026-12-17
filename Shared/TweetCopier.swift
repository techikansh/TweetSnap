import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum TweetCopier {
    struct Result {
        let png: Data
        let isTruncated: Bool
    }

    /// Fetches the post behind a link, draws it, and puts the picture on the clipboard.
    @MainActor
    static func copy(link: String, scheme: ColorScheme) async throws -> Result {
        guard let id = TweetLoader.tweetID(in: link) else { throw TweetError.noLink }
        let loaded = try await TweetLoader.load(id: id)
        guard let png = TweetRenderer.png(loaded, scheme: scheme) else { throw TweetError.badResponse }
        UIPasteboard.general.setData(png, forPasteboardType: UTType.png.identifier)
        return Result(png: png, isTruncated: loaded.tweet.isTruncated)
    }
}
