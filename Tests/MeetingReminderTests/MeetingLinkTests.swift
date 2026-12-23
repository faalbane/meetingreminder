import Foundation
import Testing
@testable import MeetingReminder

@Suite struct MeetingLinkTests {
    private func find(_ notes: String) -> MeetingLink? {
        MeetingLink.find(location: nil, url: nil, notes: notes)
    }

    @Test(arguments: [
        ("https://zoom.us/j/123456789?pwd=abc", "Zoom"),
        ("https://us02web.zoom.us/j/123456789", "Zoom"),
        ("https://acme.zoom.us/my/riley", "Zoom"),
        ("https://acme.zoom.us/w/123456789", "Zoom"),
        ("https://app.zoom.us/wc/join/123456789", "Zoom"),
        ("https://www.zoomgov.com/j/1601234567", "Zoom"),
        ("https://meet.google.com/abc-defg-hij", "Google Meet"),
        ("https://meet.google.com/abc-defg-hij?authuser=0&hs=122", "Google Meet"),
        ("https://meet.google.com/lookup/planning", "Google Meet"),
        ("https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc%40thread.v2/0?context=%7b%22Tid%22%3a%22x%22%7d", "Teams"),
        ("https://teams.microsoft.com/meet/2123456789?p=abc", "Teams"),
        ("https://teams.live.com/meet/9312345678901", "Teams"),
        ("https://gov.teams.microsoft.us/l/meetup-join/19%3ameeting_abc%40thread.v2/0", "Teams"),
        ("https://teams.cloud.microsoft/l/meetup-join/19%3ameeting_abc%40thread.v2/0", "Teams"),
        ("https://acme.webex.com/acme/j.php?MTID=m123", "Webex"),
        ("https://acme.webex.com/meet/riley", "Webex"),
        ("https://facetime.apple.com/join#v=1&p=abc&k=def", "FaceTime"),
        ("https://app.slack.com/huddle/T0123/C0456", "Slack"),
        ("https://meet.goto.com/123456789", "GoTo"),
        ("https://meet.goto.com/acme/standup", "GoTo"),
        ("https://global.gotomeeting.com/join/123456789", "GoTo"),
        ("https://v.ringcentral.com/join/123456789", "RingCentral"),
        ("https://meetings.ringcentral.com/j/1234567890", "RingCentral"),
        ("https://whereby.com/acme-standup", "Whereby"),
        ("https://acme.whereby.com/standup", "Whereby"),
        ("https://discord.gg/abc123", "Discord"),
        ("https://discord.com/channels/123/456", "Discord"),
        ("https://meet.jit.si/AcmeStandup", "Jitsi"),
    ])
    func knowsTheCallServices(address: String, service: String) throws {
        let link = try #require(find("Join here: \(address) and bring coffee"))
        #expect(link.service == service)
        #expect(link.url.absoluteString == address)
        #expect(link.action == "Join")
    }

    @Test(arguments: [
        "https://zoom.us.login-verify.example/j/123456789",
        "https://www.megazoom.us/j/123456789",
        "https://evil.example/login?next=meet.google.com/abc-defg-hij",
        "https://evil.example/zoom.us/j/123456789",
        "https://zoom.us@evil.example/j/123456789",
        "https://meet.google.com.evil.example/abc-defg-hij",
        "https://z\u{043E}\u{043E}m.us/j/123456789", // Cyrillic letters
        "https://www.google.com/url?q=https://z\u{043E}\u{043E}m.us/j/123456789",
    ])
    func aLookAlikeIsNeverCalledByAServiceName(address: String) throws {
        let link = try #require(find(address))
        #expect(link.service == nil)
        #expect(link.action == "Open link")
        #expect(link.place != "zoom.us" && link.place != "meet.google.com")
    }

    @Test func anUnknownHostIsShown() {
        #expect(find("Room: https://calls.example.com/42")?.place == "calls.example.com")
        #expect(find("https://zoom.us@evil.example/j/1")?.place == "evil.example")
        #expect(find("https://z\u{043E}\u{043E}m.us/j/1")?.place == "xn--zm-fmca.us")
        #expect(find("https://evil.example%2f.zoom.us/j/1") == nil)
    }

    @Test func aRealCallBeatsALookAlikeThatComesFirst() {
        #expect(find("https://evil.example/meet.google.com https://zoom.us/j/5")?.url.absoluteString == "https://zoom.us/j/5")
    }

    @Test(arguments: [
        ("https://zoom.us/rec/share/last-week", "https://zoom.us/j/5"),
        ("https://zoom.us/download", "https://zoom.us/j/5"),
        ("https://support.zoom.com/hc/en/article?id=1", "https://zoom.us/j/5"),
        ("https://teams.microsoft.com/l/channel/19%3aabc/General", "https://teams.microsoft.com/l/meetup-join/19%3ax/0"),
        ("https://help.webex.com/en-us/article/abc", "https://acme.webex.com/meet/riley"),
        ("https://acme.slack.com/archives/C0456", "https://app.slack.com/huddle/T0123/C0456"),
        ("https://meet.goto.com/install", "https://meet.goto.com/123456789"),
        ("https://whereby.com/information/tos", "https://whereby.com/acme-standup"),
    ])
    func aJoinLinkBeatsAnotherPageOnTheSameHost(page: String, join: String) {
        #expect(find("See \(page) first. Then join: \(join)")?.url.absoluteString == join)
        #expect(find("See \(page) first.")?.service == nil)
    }

    @Test func theLocationWinsOverTheAddressAndTheNotes() {
        let meet = "https://meet.google.com/abc-defg-hij"
        #expect(MeetingLink.find(location: "https://zoom.us/j/5", url: URL(string: meet), notes: meet)?.service == "Zoom")
        #expect(MeetingLink.find(location: "Room 4", url: URL(string: "https://zoom.us/j/5"), notes: meet)?.service == "Zoom")
        #expect(MeetingLink.find(location: "Room 4", url: nil, notes: meet)?.service == "Google Meet")
        #expect(MeetingLink.find(location: "https://maps.example.com/room-4", url: nil, notes: meet)?.service == "Google Meet")
    }

    @Test func unwrapsLinksFromMailFiltersAndGoogle() throws {
        let zoom = "https://zoom.us/j/123?pwd=a-b_c"
        let encoded = try #require(zoom.addingPercentEncoding(withAllowedCharacters: .alphanumerics))
        let safeLink = "https://nam02.safelinks.protection.outlook.com/?url=\(encoded)&data=05%7C01&sdata=x%3D&reserved=0"
        let twice = try #require(safeLink.addingPercentEncoding(withAllowedCharacters: .alphanumerics))
        for wrapped in [
            safeLink,
            "https://www.google.com/url?q=\(encoded)&sa=D&source=calendar&usg=abc",
            "https://www.google.com/url?sa=D&q=\(twice)",
            "https://urldefense.proofpoint.com/v1/url?u=\(encoded)&k=abc",
            "https://urldefense.proofpoint.com/v2/url?u=https-3A__zoom.us_j_123-3Fpwd-3Da-2Db-5Fc&d=DwMFaQ&c=x&e=",
            "https://urldefense.com/v3/__https://zoom.us/j/123?pwd=a-b_c__;!!N11eV2iwtfs!abc-def_1$",
            "https://urldefense.com/v3/__https:/zoom.us/j/123?pwd=a-b_c__;!!N11eV2iwtfs!abc-def_1$",
        ] {
            #expect(find("Join: <\(wrapped)>")?.url.absoluteString == zoom, "\(wrapped)")
        }
    }

    @Test func putsBackTheCharactersThatProofpointHides() {
        // Base64 of "%%%%%%" for the single stars, and of "::::" for the run of four.
        #expect(find("https://urldefense.com/v3/__https://teams.microsoft.com/l/meetup-join/19*3ax*40y/0?context=*7b*22T*22*7d__;JSUlJSUl!!N1!a$")?
            .url.absoluteString == "https://teams.microsoft.com/l/meetup-join/19%3ax%40y/0?context=%7b%22T%22%7d")
        #expect(find("https://urldefense.com/v3/__https://zoom.us/j/1?a=**Cb__;Ojo6Og!!N1!a$")?.url.absoluteString == "https://zoom.us/j/1?a=::::b")
    }

    @Test func aWrappedLookAlikeIsStillALookAlike() {
        let link = find("https://nam02.safelinks.protection.outlook.com/?url=https%3A%2F%2Fzoom.us.evil.example%2Fj%2F1&data=x")
        #expect(link?.service == nil && link?.place == "zoom.us.evil.example")
    }

    @Test(arguments: [
        "(https://zoom.us/j/1)", "<https://zoom.us/j/1>", "\"https://zoom.us/j/1\"", "[Join](https://zoom.us/j/1)", "**https://zoom.us/j/1**",
        "Join:https://zoom.us/j/1.", "HTTPS://zoom.us/j/1, thanks", "https://zoom.us/j/1<br>Passcode", "会议：https://zoom.us/j/1，谢谢",
        "(zoom.us/j/1)", "Zoom:zoom.us/j/1!",
    ])
    func seesWhereALinkBeginsAndEnds(text: String) {
        #expect(find(text)?.url.absoluteString == "https://zoom.us/j/1")
    }

    @Test func aLinkCanHaveBracketsOfItsOwn() {
        #expect(find("(see https://example.com/room_(big))")?.url.absoluteString == "https://example.com/room_(big)")
    }

    /// Anybody can send an invitation, and until its notes are read no other meeting shows up.
    @Test(arguments: [
        ("https://urldefense.com/v3/__https://a.co/", "__;"), ("https://urldefense.com", "/v3/__"), ("https://urldefense.com/v3/__", "**A"),
        ("https://urldefense.com/v2/url?u=", "-3A_"), ("https://a.co/", "("), ("", "(http://a.co"), ("", "{http://a.co"), ("", "a.b.co/ "),
        ("", "://"), ("", "&amp;"),
    ])
    func readsNotesMadeToHoldItUpInNoTime(start: String, part: String) {
        let notes = start + String(repeating: part, count: 20_000 / part.count)
        // The time of this thread alone, because other tests run at the same time.
        let before = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        _ = MeetingLink.find(location: nil, url: URL(string: notes), notes: notes)
        #expect(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - before < 1_000_000_000)
    }

    @Test func readsLinksFromWebPageNotes() {
        let html = #"<p>Hi</p><a href="https://acme.webex.com/acme/j.php?MTID=m123&amp;x=1">Join the meeting</a>"#
        #expect(find(html)?.url.absoluteString == "https://acme.webex.com/acme/j.php?MTID=m123&x=1")
    }

    @Test func usesASecureConnection() {
        #expect(find("Dial in at zoom.us/j/123, thanks")?.url.absoluteString == "https://zoom.us/j/123")
        #expect(find("http://zoom.us/j/123")?.url.absoluteString == "https://zoom.us/j/123")
        #expect(find("calls.example.com/42")?.url.absoluteString == "https://calls.example.com/42")
        #expect(find("http://intranet.example/room")?.url.absoluteString == "http://intranet.example/room", "may not offer https")
    }

    @Test(arguments: [
        "mailto:riley@example.com", "tel:+15550100", "zoommtg://zoom.us/join?confno=1", "file:///etc/hosts",
        "javascript:alert(1)", "ftp://zoom.us/j/1", "riley@zoom.us/j/1", "https://", "node.js/react", "v1.2.3/notes", "no link at all", "",
    ])
    func opensNothingButWebPages(text: String) {
        #expect(find(text) == nil)
        #expect(URL(string: text).flatMap(MeetingLink.init) == nil)
    }

    @Test(arguments: [
        "https://support.google.com/a/users/answer/9282720", "https://tel.meet/abc-defg-hij?pin=123", "https://aka.ms/JoinTeamsMeeting?omkt=en-US",
        "https://calendar.google.com/calendar/event?action=VIEW&eid=abc", "https://www.google.com/calendar/event?eid=abc",
        "https://zoom.us/u/abcd", "https://teams.microsoft.com/meetingOptions/?organizerId=1",
    ])
    func leavesOutLinksThatNeverLeadIntoTheMeeting(address: String) {
        #expect(find(address) == nil)
        #expect(find("\(address) https://calls.example.com/42")?.place == "calls.example.com")
    }
}
