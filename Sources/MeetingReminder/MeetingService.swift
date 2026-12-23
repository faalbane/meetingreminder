import Foundation

/// The call services we know, and what a link into a call looks like on each of them.
enum MeetingService {
    private struct Pages {
        let domains: [String]
        /// A pattern for the path. Without it, every recording and help page would look like a call.
        let path: String

        func contain(_ url: URL) -> Bool {
            domains.contains(where: url.isOn) && url.path().range(of: path, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    private static let calls: [(service: String, pages: Pages)] = [
        ("Zoom", Pages(domains: ["zoom.us", "zoom.com", "zoomgov.com"], path: "^/(j|w|s|my|wc)/.")),
        ("Google Meet", Pages(domains: ["meet.google.com"], path: "^/([a-z]{3}-[a-z]{4}-[a-z]{3}\\b|lookup/.)")),
        ("Teams", Pages(domains: ["teams.microsoft.com", "teams.live.com", "teams.microsoft.us", "teams.cloud.microsoft"], path: "^/(l/meetup-join|meet)/.")),
        ("Webex", Pages(domains: ["webex.com"], path: "^/(meet|join|wbxmjs/joinservice)/.|/[jg]\\.php$")),
        ("FaceTime", Pages(domains: ["facetime.apple.com"], path: "^/join")),
        ("Slack", Pages(domains: ["slack.com"], path: "^/huddle/.")),
        ("GoTo", Pages(domains: ["meet.goto.com"], path: "^/(?!install\\b).")),
        ("GoTo", Pages(domains: ["gotomeeting.com"], path: "^/join/.")),
        ("RingCentral", Pages(domains: ["ringcentral.com"], path: "^/(j|join)/.")),
        ("Whereby", Pages(domains: ["whereby.com"], path: "^/(?!(information|blog|user|org|pricing|download)\\b)[^/]+/?$")),
        ("Discord", Pages(domains: ["discord.gg"], path: "^/.")),
        ("Discord", Pages(domains: ["discord.com", "discordapp.com"], path: "^/(invite|channels|events)/.")),
        ("Jitsi", Pages(domains: ["meet.jit.si"], path: "^/(?!static/).")),
    ]

    /// Help, phone numbers, meeting options and the event's own page.
    private static let clutter = [
        Pages(domains: ["support.google.com", "calendar.google.com", "tel.meet", "dialin.teams.microsoft.com"], path: ""),
        Pages(domains: ["google.com"], path: "^/calendar\\b"),
        Pages(domains: ["aka.ms"], path: "^/jointeamsmeeting"),
        Pages(domains: ["teams.microsoft.com"], path: "^/meetingoptions"),
        Pages(domains: ["zoom.us", "zoomgov.com"], path: "^/(u|zoomconference)\\b"),
    ]

    /// The service whose call this address opens, or nil when we do not know it to open one.
    static func name(for url: URL) -> String? {
        calls.first { $0.pages.contain(url) }?.service
    }

    /// Links that come with an invitation but never lead into the meeting.
    static func isClutter(_ url: URL) -> Bool {
        clutter.contains { $0.contain(url) }
    }
}

extension URL {
    /// Whether the host is this domain or one below it. `zoom.us.example.com` is not on `zoom.us`.
    func isOn(_ domain: String) -> Bool {
        guard let host = host()?.lowercased() else { return false }
        return host == domain || host.hasSuffix("." + domain)
    }
}
