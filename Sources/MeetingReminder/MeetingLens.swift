import AppKit

/// NextUp's app for taking notes in calls. When the person wants it, joining a meeting gets it ready.
@MainActor
enum MeetingLens {
    #if !APPSTORE
    static let page = URL(string: "https://nextuptechnologies.co/mac#meetinglens")!
    #endif

    /// The one from the website, or the one from the App Store.
    static var isInstalled: Bool {
        ["co.nextuptechnologies.meetinglens", "co.nextuptechnologies.meetinglens.appstore"].contains {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
        }
    }

    static func link(for title: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "meetinglens"
        parts.host = "meeting"
        parts.queryItems = [URLQueryItem(name: "title", value: title)]
        return parts.url
    }

    /// Opens it behind the call, which has just come to the front.
    static func prepare(for meeting: Meeting) {
        guard isInstalled, let link = link(for: meeting.fullTitle) else { return }
        let behind = NSWorkspace.OpenConfiguration()
        behind.activates = false
        NSWorkspace.shared.open(link, configuration: behind)
    }
}
