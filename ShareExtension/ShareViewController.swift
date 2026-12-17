import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Runs when TweetSnap is picked in the share sheet: copies the post as an image, shows a pill, closes.
final class ShareViewController: UIViewController {
    private let status = PillStatus()
    private var work: Task<Void, Never>?
    private var pill: UIView?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        let host = UIHostingController(rootView: PillView(status: status))
        host.view.backgroundColor = .clear
        host.view.alpha = 0
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        pill = host.view

        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(close)))
        work = Task { await run() }
    }

    /// iOS shows share extensions in an opaque sheet. Clearing the views behind ours leaves only the pill.
    /// If a future iOS changes this, the sheet comes back but copying still works.
    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        var ancestor = view.superview
        while let current = ancestor {
            current.backgroundColor = .clear
            ancestor = current.superview
        }
    }

    /// Fading in here keeps the pill from riding up the screen with the invisible sheet.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIView.animate(withDuration: 0.15) { self.pill?.alpha = 1 }
    }

    private func run() async {
        let scheme: ColorScheme = traitCollection.userInterfaceStyle == .light ? .light : .dark
        do {
            let result = try await TweetCopier.copy(link: await sharedLink(), scheme: scheme)
            guard !Task.isCancelled else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            status.state = result.isTruncated ? .copiedPartly : .copied
            try? await Task.sleep(for: .seconds(result.isTruncated ? 2.5 : 1.2))
        } catch {
            guard !Task.isCancelled else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            status.state = .failed(error.localizedDescription)
            try? await Task.sleep(for: .seconds(2.5))
        }
        guard !Task.isCancelled else { return }
        close()
    }

    @objc private func close() {
        work?.cancel()
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// Apps hand over a link either as a URL or inside text, so this collects both.
    private func sharedLink() async -> String {
        var found: [String] = []
        for case let item as NSExtensionItem in extensionContext?.inputItems ?? [] {
            for provider in item.attachments ?? [] {
                for type in [UTType.url, .plainText] where provider.hasItemConformingToTypeIdentifier(type.identifier) {
                    switch try? await provider.loadItem(forTypeIdentifier: type.identifier) {
                    case let url as URL: found.append(url.absoluteString)
                    case let text as String: found.append(text)
                    case let data as Data: found.append(String(decoding: data, as: UTF8.self))
                    default: break
                    }
                }
            }
            if let text = item.attributedContentText?.string { found.append(text) }
        }
        return found.joined(separator: " ")
    }
}
