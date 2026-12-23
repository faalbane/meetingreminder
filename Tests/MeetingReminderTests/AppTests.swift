import Foundation
import Testing
@testable import MeetingReminder

@MainActor
struct PillControllerTests {
    private func isWanted(shown: Bool = true, alerting: Bool = false, card: Bool = false, access: CalendarAccess = .granted, loaded: Bool = true) -> Bool {
        PillController.isWanted(isShown: shown, isAlerting: alerting, isCardOpen: card, access: access, isLoaded: loaded)
    }

    @Test func isThereUnlessThePersonHidIt() {
        #expect(isWanted() && !isWanted(shown: false))
        #expect(isWanted(access: .refused), "it says that access is off")
    }

    @Test func aHiddenPillComesOutForAnAlertAndForItsCard() {
        #expect(isWanted(shown: false, alerting: true) && isWanted(shown: false, card: true))
    }

    @Test func staysAwayUntilThereIsSomethingToSay() {
        #expect(!isWanted(access: .notAsked) && !isWanted(loaded: false))
    }
}

@MainActor
struct JoinButtonTests {
    @Test(arguments: [("https://zoom.us/j/1", "Join Standup with Zoom"), ("https://docs.example.com/a", "Open docs.example.com")])
    func promisesACallOnlyWhenItKnowsOne(address: String, help: String) throws {
        let link = try #require(URL(string: address).flatMap(MeetingLink.init))
        #expect(JoinButton(link: link, title: "Standup", join: {}).help == help)
    }
}

struct CalendarProblemTests {
    @Test func onlyFullAccessIsFine() {
        #expect(CalendarProblem(access: .granted) == nil)
        #expect([CalendarAccess.notAsked, .refused, .addOnly, .restricted].map { CalendarProblem(access: $0) } == [.notAsked, .refused, .addOnly, .restricted])
    }

    @Test func offersAWayOutWhenThereIsOne() {
        #expect([CalendarProblem.notAsked, .refused, .addOnly, .noAccount].allSatisfy { $0.button != nil })
        #expect(CalendarProblem.restricted.button == nil)
    }
}

@MainActor
struct MeetingLensTests {
    @Test(arguments: ["Standup", "R&D: what's next? 50% + more", "Café ☕️ #1"])
    func passesTheTitleOn(title: String) throws {
        let link = try #require(MeetingLens.link(for: title))
        #expect(link.scheme == "meetinglens" && link.host() == "meeting")
        #expect(URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems == [URLQueryItem(name: "title", value: title)])
    }
}

struct DemoCalendarTests {
    @Test(arguments: [at(0, 1), at(9, 55, 48), at(12), at(23, 50)])
    func isABelievableDayAtAnyTime(now: Date) async throws {
        let calendar = DemoCalendar(now: now, calendar: .newYork)
        let contents = await calendar.load(Agenda.window(from: now, calendar: .newYork), syncs: false)
        let meetings = Agenda.meetings(in: contents.events, hiding: [], onlyWithLinkOrPeople: false)
        #expect(meetings.count == 7)
        let first = try #require(meetings.first)
        #expect(first.id == calendar.standup && first.link?.service == "Zoom" && (240..<300).contains(first.start.timeIntervalSince(now)))
        #expect(Set(meetings.compactMap { $0.link?.service }) == ["Zoom", "Google Meet", "Teams", "Webex"])
        #expect(meetings.count { $0.link == nil } == 1)
    }
}
