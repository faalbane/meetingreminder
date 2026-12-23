import Foundation

/// The link that opens a meeting's call.
struct MeetingLink: Hashable, Sendable {
    let url: URL
    /// Nil when we do not know the address to open a call. Then the button must not claim that it does.
    let service: String?

    /// Only web addresses become a link, so nothing else can ever be opened.
    init?(_ address: URL) {
        // Read again from its text, a host in foreign letters is written like "xn--zm-fmca.us", so nobody
        // takes it for another one.
        guard let address = URL(string: address.unwrapped.absoluteString),
              let scheme = address.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = address.host(), !host.isEmpty, !host.contains("%") else { return nil }
        service = MeetingService.name(for: address)
        url = service == nil ? address : address.overHTTPS
    }

    /// The service, or else the host the link really goes to.
    var place: String { service ?? url.host() ?? "" }
    var action: String { service == nil ? "Open link" : "Join" }

    /// Finds the link to join with. The location wins over the notes, because people put their own link
    /// there while their calendar adds another one by itself.
    static func find(location: String?, url: URL?, notes: String?) -> MeetingLink? {
        let links = links(in: location) + [url.flatMap(MeetingLink.init)].compactMap { $0 } + links(in: notes)
        return links.first { $0.service != nil } ?? links.first { !MeetingService.isClutter($0.url) }
    }

    /// No invitation has its link further down, and reading endless notes would hold up the calendar.
    private static let longestText = 20_000

    private static func links(in text: String?) -> [MeetingLink] {
        guard let start = text?.unicodeScalars.prefix(longestText) else { return [] }
        // Notes that came as a web page still hold "&amp;" inside their links.
        return String(start).replacingOccurrences(of: "&amp;", with: "&").webAddresses.compactMap(MeetingLink.init)
    }
}

private extension URL {
    var overHTTPS: URL {
        var parts = URLComponents(url: self, resolvingAgainstBaseURL: false)
        parts?.scheme = "https"
        return parts?.url ?? self
    }
}
