import ImageIO
import SwiftUI
import UniformTypeIdentifiers

enum TweetRenderer {
    /// Draws the post and returns it as PNG data.
    @MainActor
    static func png(_ loaded: LoadedTweet, scheme: ColorScheme) -> Data? {
        let renderer = ImageRenderer(content: TweetCard(loaded: loaded).environment(\.colorScheme, scheme))
        // Share extensions get killed above roughly 120 MB, so big cards are drawn less densely.
        var size = CGSize.zero
        renderer.render { measured, _ in size = measured }
        renderer.scale = min(3, (5_000_000 / max(size.width * size.height, 1)).squareRoot())
        renderer.isOpaque = true
        // The card's height is rarely a whole number of pixels, which leaves a black line in the last row.
        guard let full = renderer.cgImage,
              let image = full.cropping(to: CGRect(x: 0, y: 0, width: full.width, height: full.height - 1))
        else { return nil }

        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
