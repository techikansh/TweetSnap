import SwiftUI

/// iOS needs an app to carry the share extension. This one explains the setup and lets you try a link.
struct ContentView: View {
    @Environment(\.colorScheme) private var scheme
    @State private var link = ""
    @State private var preview: UIImage?
    @State private var message: String?
    @State private var isWorking = false
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("In the X app") {
                    Label("Tap the share button on a post", systemImage: "1.circle")
                    Label("Tap Share via…", systemImage: "2.circle")
                    Label("Pick TweetSnap, then paste the image anywhere", systemImage: "3.circle")
                }
                Section {
                    Text("If TweetSnap isn't in the row of apps, scroll to the end, tap More, then Edit, and add it to your favourites.")
                        .foregroundStyle(.secondary)
                }
                Section("Try a link here") {
                    TextField("https://x.com/…/status/…", text: $link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isTyping)
                        .submitLabel(.go)
                        .onSubmit { Task { await copy() } }
                    Button(isWorking ? "Copying…" : "Copy as image") { Task { await copy() } }
                        .disabled(link.isEmpty || isWorking)
                    if let message { Text(message).foregroundStyle(.secondary) }
                    if let preview {
                        Image(uiImage: preview).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                if let install = InstallInfo.current {
                    Section("Last install") {
                        LabeledContent("Installed", value: InstallInfo.format(install.installed))
                        LabeledContent("Works until", value: InstallInfo.format(install.expires))
                    }
                }
            }
            .navigationTitle("TweetSnap")
        }
    }

    private func copy() async {
        isTyping = false
        isWorking = true
        defer { isWorking = false }
        do {
            let result = try await TweetCopier.copy(link: link, scheme: scheme)
            preview = UIImage(data: result.png)
            message = result.isTruncated ? "Copied, but this long post is cut off" : "Copied"
        } catch {
            preview = nil
            message = error.localizedDescription
        }
    }
}
