# TweetSnap

Share a post from X, pick TweetSnap, and an image of the post is on your clipboard, ready to paste into ChatGPT, Claude or anywhere else.

No login, no server, no screenshot cropping.

<table>
  <tr>
    <th width="33%">1. Share a post</th>
    <th width="33%">2. Wait for "Copied"</th>
    <th width="33%">3. Paste the image</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/share-sheet.png" alt="The iOS share sheet for a NASA Earth post, with TweetSnap in the row of apps"></td>
    <td valign="top"><img src="docs/copied.png" alt="A pill at the top of the screen with a green check mark and the word Copied"></td>
    <td valign="top"><img src="docs/post-dark.png" alt="The copied image: the post with its author, full text, two photos, date, reply and like counts, and link"></td>
  </tr>
</table>

## What the image looks like

It follows your iPhone's light or dark mode, and keeps the author, text, photos, date, reply and like counts, and the link to the post.

<table>
  <tr>
    <th width="33%">Text only</th>
    <th width="33%">Four photos</th>
    <th width="33%">Light mode</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/post-short.png" alt="A short text post in dark mode"></td>
    <td valign="top"><img src="docs/post-photos.png" alt="A post with four photos of Earth in a two by two grid"></td>
    <td valign="top"><img src="docs/post-light.png" alt="A post with two photos in light mode"></td>
  </tr>
</table>

Quoted posts, link previews and Community Notes are drawn too.

## Try a link in the app

You can also paste a link into the app itself and see the image before you use it.

<img src="docs/app.png" width="300" alt="The TweetSnap app after copying a link, showing Copied and a preview of the image">

<sub>Screenshots are from the iOS 27.3 Simulator. It doesn't have the X app, so the share sheet shown is Safari's. The post images are what TweetSnap's own drawing code produced. Example posts are by [@NASAEarth](https://x.com/NASAEarth/status/2041565171953402259), [@NASA](https://x.com/NASA/status/2046969982131507400) and [@jack](https://x.com/jack/status/20).</sub>

## Put it on your iPhone

You need a Mac with Xcode, an iPhone on iOS 17 or later, a cable and an Apple ID. A free Apple ID works.

1. Install Xcode from the Mac App Store and open it once so it can finish setting up. Let it download iOS support if it asks.
2. Open `TweetSnap.xcodeproj`.
3. In Xcode's settings, under Accounts, sign in with your Apple ID.
4. Click the blue TweetSnap project icon. Under Signing & Capabilities, choose your team for **both** targets, TweetSnap and ShareExtension. If Xcode says the bundle identifier is taken, change `com.techikansh.TweetSnap` to something else, keep the extension's as the same name plus `.Share`, and set `BUNDLE_ID` at the top of `reinstall.command` to the new name.
5. Connect the iPhone by cable and trust the Mac. Turn on Settings > Privacy & Security > Developer Mode on the phone, which restarts it.
6. Choose the iPhone at the top of Xcode and press Run.
7. If the phone refuses to open the app, trust your Apple ID under Settings > General > VPN & Device Management.
8. In X, tap share on a post, then Share via…. If TweetSnap isn't in the row of apps, scroll to the end, tap More, then Edit, and add it.

## Every 7 days

With a free Apple ID, the app stops opening after 7 days. To get 7 more, plug in the iPhone, unlock it, and double-click `reinstall.command` (or run `./reinstall.command` in Terminal). If the iPhone asks whether to trust the computer, tap Trust and enter your passcode. The script unpairs the iPhone again when it finishes, because a paired Mac can install apps over Wi-Fi. It prints the new expiry date, and the app shows the install and expiry dates at the bottom of its main screen. You can run it early; the 7 days start again each time.

A paid Apple Developer membership extends this to a year.

## How it works

iOS doesn't let a share extension take a screenshot of another app. X passes along the link to the post, so TweetSnap fetches the post from the public endpoint X uses for posts embedded on websites (plus the public post page for long posts), draws it, and copies the PNG. There is no login and no server of ours.

- `Shared/` fetches and draws the post.
- `ShareExtension/` is what runs from the share sheet, including the pill.
- `App/` is the small app iOS requires around the extension. You can paste a link there to try it.

## Limits

- Long posts: X's endpoint only returns about the first 280 characters, so TweetSnap reads the rest from the post's public web page. Beyond 6,000 characters, or if the page can't be read, the image and the pill both say the post is cut off.
- Posts from private accounts, and deleted posts, can't be fetched.
- Videos appear as a still frame. Only the first four photos are drawn. Polls are not drawn.
- Both sources are undocumented, so X could change or close them.
