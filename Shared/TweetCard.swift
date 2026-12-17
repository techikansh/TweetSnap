import SwiftUI

/// Draws a post. Everything is preloaded, so this can be rendered straight to an image.
struct TweetCard: View {
    let loaded: LoadedTweet
    @Environment(\.colorScheme) private var scheme

    private var tweet: Tweet { loaded.tweet }
    private var theme: Theme { Theme(scheme) }
    private var contentWidth: CGFloat { width - 32 }

    /// Long posts get a wider card. A tall, thin image becomes unreadable once an AI app shrinks it.
    private var width: CGFloat {
        let length = CGFloat(tweet.displayText.count + (tweet.quotedTweet?.value.displayText.count ?? 0))
        return (390 * max(1, min(length / 900, 5.3)).squareRoot()).rounded()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header(tweet, avatarSize: 44)
            if let name = tweet.inReplyToScreenName {
                Text("Replying to \(Text("@\(name)").foregroundStyle(theme.accent))")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.secondary)
            }
            content(tweet, fontSize: 17, width: contentWidth)
            if let card = tweet.shownCard { linkCard(card) }
            if let quoted = tweet.quotedTweet?.value { quote(quoted) }
            if let note = tweet.birdwatchPivot, let text = note.subtitle?.text {
                communityNote(title: note.title ?? "Readers added context", text: text)
            }
            footer
        }
        .padding(16)
        .frame(width: width, alignment: .leading)
        .background(theme.background)
        .foregroundStyle(theme.text)
    }

    // MARK: Pieces

    private func header(_ tweet: Tweet, avatarSize: CGFloat) -> some View {
        HStack(spacing: 10) {
            avatar(tweet, size: avatarSize)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(tweet.user.name.decodingHTMLEntities).fontWeight(.bold).lineLimit(1)
                    if let color = badgeColor(tweet.user) {
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 14)).foregroundStyle(color)
                    }
                }
                Text("@\(tweet.user.screenName)").foregroundStyle(theme.secondary).lineLimit(1)
            }
            .font(.system(size: 15))
        }
    }

    @ViewBuilder
    private func avatar(_ tweet: Tweet, size: CGFloat) -> some View {
        if let image = tweet.avatarURL.flatMap({ loaded.images[$0] }) {
            Image(decorative: image, scale: 1).resizable().scaledToFill()
                .frame(width: size, height: size).clipShape(Circle())
        } else {
            Circle().fill(theme.border).frame(width: size, height: size)
                .overlay(Text(tweet.user.name.prefix(1)).fontWeight(.bold))
        }
    }

    private func badgeColor(_ user: Tweet.User) -> Color? {
        switch user.verifiedType {
        case "Business": Color(red: 0.89, green: 0.70, blue: 0.25)
        case "Government": theme.secondary
        default: user.isBlueVerified == true ? theme.accent : nil
        }
    }

    @ViewBuilder
    private func content(_ tweet: Tweet, fontSize: CGFloat, width: CGFloat) -> some View {
        let text = tweet.displayText
        if !text.isEmpty {
            Text(highlighted(text + (tweet.isTruncated ? "…" : ""), in: tweet))
                .font(.system(size: fontSize))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        if tweet.isTruncated {
            Label("Long post: only the beginning is shown here.", systemImage: "scissors")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.warning)
                .fixedSize(horizontal: false, vertical: true)
        }
        if !tweet.shownMedia.isEmpty { mediaGrid(tweet, width: width) }
    }

    /// Two per row at equal height, so no photo is cropped.
    private func mediaGrid(_ tweet: Tweet, width: CGFloat) -> some View {
        let media = tweet.shownMedia
        let hidden = (tweet.mediaDetails?.count ?? 0) - media.count
        let gap: CGFloat = 4
        return VStack(alignment: .leading, spacing: gap) {
            ForEach(Array(stride(from: 0, to: media.count, by: 2)), id: \.self) { start in
                let row = Array(media[start..<min(start + 2, media.count)])
                let ratios = row.map(aspectRatio)
                let usable = width - gap * CGFloat(row.count - 1)
                let height = min(usable / ratios.reduce(0, +), self.width > 390 ? 320 : 620)
                HStack(spacing: gap) {
                    ForEach(row.indices, id: \.self) { index in
                        mediaTile(row[index]).frame(width: height * ratios[index], height: height)
                    }
                }
            }
            if hidden > 0 {
                Text("+\(hidden) more not shown").font(.system(size: 13)).foregroundStyle(theme.secondary)
            }
        }
    }

    private func aspectRatio(_ media: Tweet.Media) -> CGFloat {
        guard let image = loaded.images[media.sizedURL] else { return 16 / 9 }
        return CGFloat(image.width) / CGFloat(image.height)
    }

    private func mediaTile(_ media: Tweet.Media) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let image = loaded.images[media.sizedURL] {
                Image(decorative: image, scale: 1).resizable()
            } else {
                theme.border.overlay(Text("Image didn't load").font(.system(size: 13)).foregroundStyle(theme.secondary))
            }
            if media.type != "photo" {
                Label(mediaLabel(media), systemImage: "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.black.opacity(0.75), in: Capsule())
                    .padding(8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(theme.border))
    }

    private func mediaLabel(_ media: Tweet.Media) -> String {
        guard media.type == "video" else { return "GIF" }
        guard let millis = media.videoInfo?.durationMillis else { return "Video" }
        let seconds = millis / 1000
        return "Video \(seconds / 60):" + String(format: "%02d", seconds % 60)
    }

    private func linkCard(_ card: Tweet.LinkCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let image = card.imageURL.flatMap({ loaded.images[$0] }) {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            }
            VStack(alignment: .leading, spacing: 2) {
                if let domain = card.domain { Text(domain).foregroundStyle(theme.secondary) }
                if let title = card.title { Text(title.decodingHTMLEntities) }
            }
            .font(.system(size: 15))
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
        }
        .boxed(theme)
    }

    private func quote(_ quoted: Tweet) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header(quoted, avatarSize: 28)
            content(quoted, fontSize: 15, width: contentWidth - 24)
            if let date = quoted.date {
                Text(Self.format(date)).font(.system(size: 13)).foregroundStyle(theme.secondary)
            }
        }
        .padding(12)
        .boxed(theme)
    }

    private func communityNote(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "person.2.fill").font(.system(size: 14, weight: .bold))
            Text(text.decodingHTMLEntities).font(.system(size: 15))
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(12)
        .boxed(theme)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let date = tweet.date { Text(Self.format(date)) }
            HStack(spacing: 14) {
                if let replies = tweet.conversationCount {
                    Label(replies.formatted(.number.notation(.compactName)), systemImage: "bubble.left")
                }
                if let likes = tweet.favoriteCount {
                    Label(likes.formatted(.number.notation(.compactName)), systemImage: "heart")
                }
            }
            Text(tweet.permalink)
        }
        .font(.system(size: 14))
        .foregroundStyle(theme.secondary)
    }

    // MARK: Text

    private func highlighted(_ text: String, in tweet: Tweet) -> AttributedString {
        var result = AttributedString(text)
        // Simple boundaries, because the Unicode default doesn't treat "space then @" as outside a word.
        var ranges = text.ranges(of: #/\B(?:[@#]\w+|\$[A-Za-z]{1,6}\b)/#.wordBoundaryKind(.simple))
        for link in tweet.entities?.urls ?? [] {
            if let shown = link.displayUrl { ranges += text.ranges(of: shown) }
        }
        for range in ranges {
            if let range = Range(range, in: result) { result[range].foregroundColor = theme.accent }
        }
        return result
    }

    /// Absolute date with time zone, so whoever reads the image can tell when it was posted.
    private static func format(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute().timeZone())
    }
}

private struct Theme {
    let background, text, secondary, border, accent, warning: Color

    init(_ scheme: ColorScheme) {
        let dark = scheme == .dark
        background = dark ? .black : .white
        text = dark ? Color(white: 0.91) : Color(white: 0.07)
        secondary = dark ? Color(red: 0.51, green: 0.54, blue: 0.56) : Color(red: 0.33, green: 0.39, blue: 0.44)
        border = dark ? Color(white: 0.2) : Color(white: 0.83)
        accent = Color(red: 0.11, green: 0.61, blue: 0.94)
        warning = dark ? Color(red: 1, green: 0.76, blue: 0.3) : Color(red: 0.65, green: 0.4, blue: 0)
    }
}

private extension View {
    func boxed(_ theme: Theme) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(theme.border))
    }
}
