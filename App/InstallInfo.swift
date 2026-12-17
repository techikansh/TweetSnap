import Foundation

/// When this copy was installed and when it stops opening, read from the signing profile inside the app.
/// `reinstall.command` gets a new profile on every run, so the profile's creation date is the install date.
struct InstallInfo: Decodable {
    let installed: Date
    let expires: Date

    private enum CodingKeys: String, CodingKey {
        case installed = "CreationDate"
        case expires = "ExpirationDate"
    }

    /// Nil in the simulator, where apps have no signing profile.
    static let current: InstallInfo? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return InstallInfo(profile: data)
    }()

    /// The profile is a signed container with a plain property list in the middle.
    init?(profile: Data) {
        guard let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let info = try? PropertyListDecoder().decode(InstallInfo.self, from: profile[start.lowerBound..<end.upperBound])
        else { return nil }
        self = info
    }

    /// For example "23 September 2026, 14:05".
    static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "d MMMM yyyy, HH:mm"
        return formatter.string(from: date)
    }
}
