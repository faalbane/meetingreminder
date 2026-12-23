import Foundation
import Testing
@testable import MeetingReminder

@Suite struct AgendaTests {
    private func meetings(_ events: [CalendarEvent], hiding: Set<String> = [], onlyWithLinkOrPeople: Bool = false) -> [Meeting] {
        Agenda.meetings(in: events, hiding: hiding, onlyWithLinkOrPeople: onlyWithLinkOrPeople)
    }

    @Test func ignoresAllDayCancelledAndDeclinedEvents() {
        var allDay = CalendarEvent.test("Conference", at(0), minutes: 1440)
        allDay.isAllDay = true
        var cancelled = CalendarEvent.test("Cancelled", at(10))
        cancelled.isCancelled = true
        var declined = CalendarEvent.test("Declined", at(11))
        declined.isDeclined = true
        #expect(meetings([allDay, cancelled, declined, .test("Standup", at(12))]).map(\.title) == ["Standup"])
    }

    @Test func aMeetingOnTwoCalendarsShowsOnce() {
        let work = CalendarEvent.test("Standup", at(10), on: .work)
        let shared = CalendarEvent.test("Standup", at(10), on: .home, link: "https://zoom.us/j/1")
        #expect(meetings([work, shared]) == meetings([shared, work]))
        #expect(meetings([work, shared]).map(\.link?.service) == ["Zoom"], "the copy with the link")
        #expect(meetings([work, shared], hiding: ["home"]).map(\.calendar) == [.work])
        #expect(meetings([work, .test("Standup", at(10), on: .home)]) == meetings([.test("Standup", at(10), on: .home), work]))
    }

    @Test func everyRepeatOfAMeetingIsItsOwn() {
        #expect(meetings([.test("Standup", at(10)), .test("Standup", at(10, day: 15))]).count == 2)
    }

    @Test func decliningOneCopyKeepsTheOther() {
        var declined = CalendarEvent.test("Standup", at(10), on: .home)
        declined.isDeclined = true
        #expect(meetings([declined, .test("Standup", at(10), on: .work)]).map(\.calendar) == [.work])
    }

    @Test func leavesOutCalendarsAndEntriesThePersonDoesNotWant() {
        let events: [CalendarEvent] = [
            .test("Lunch", at(12)), .test("Client", at(13), link: "https://calls.example.com/4"),
            .test("Interview", at(14), people: true), .test("Dentist", at(15), on: .home, people: true),
        ]
        #expect(meetings(events, hiding: ["home"]).map(\.title) == ["Lunch", "Client", "Interview"])
        #expect(meetings(events, onlyWithLinkOrPeople: true).map(\.title) == ["Client", "Interview", "Dentist"])
    }

    @Test func sortsByTimeAndPutsCallsFirst() {
        let events: [CalendarEvent] = [
            .test("Later", at(11)), .test("A walk", at(10)),
            .test("Standup", at(10), link: "https://zoom.us/j/1"), .test("Docs", at(10), link: "https://docs.example.com"),
        ]
        #expect(meetings(events).map(\.title) == ["Standup", "A walk", "Docs", "Later"])
    }

    @Test func tidiesTitlesAndLengths() {
        let messy = CalendarEvent(id: "1", title: "  Design\n review ", start: at(10), end: at(10), calendar: .work)
        #expect(meetings([messy]).map(\.title) == ["Design review"])
        #expect(meetings([messy])[0].end > at(10), "or it would be over before it rings")
        #expect(meetings([CalendarEvent(id: "1", title: nil, start: at(10), end: at(11), calendar: .work)])[0].title == "Untitled meeting")
        #expect(meetings([CalendarEvent(id: "1", title: " ", start: at(10), end: at(11), calendar: .work)])[0].title == "Untitled meeting")
    }

    @Test func groupsByDay() {
        let night = Meeting.test("Night shift", at(23, day: 13), minutes: 660)
        let over = Meeting.test("Over", at(8))
        let list = [night, over, .test("Standup", at(10)), .test("Late", at(23, 59)), .test("Early", at(0, day: 15))]
        let days = Agenda.days(of: list, now: at(9), calendar: .newYork)
        #expect(days.map(\.title) == ["Today", "Tomorrow"])
        #expect(days.map { $0.meetings.map(\.title) } == [["Night shift", "Standup", "Late"], ["Early"]])
        #expect(Agenda.days(of: [.test("Early", at(8, day: 15))], now: at(9), calendar: .newYork).map(\.title) == ["Tomorrow"])
        #expect(Agenda.days(of: [], now: at(9), calendar: .newYork).isEmpty)
    }

    @Test func looksUntilTheEndOfTomorrowAlsoWhenTheClocksChange() {
        #expect(Agenda.window(from: at(9), calendar: .newYork) == DateInterval(start: at(9), end: at(0, day: 16)))
        let spring = Agenda.window(from: at(0, day: 7, month: 3), calendar: .newYork)
        #expect(spring.end == at(0, day: 9, month: 3) && spring.duration == 47 * 3600)
        let autumn = Agenda.window(from: at(0, day: 31), calendar: .newYork)
        #expect(autumn.end == at(0, day: 2, month: 11) && autumn.duration == 49 * 3600)

        let sunday = Meeting.test("Sunday", at(23, 30, day: 1, month: 11))
        #expect(Agenda.days(of: [sunday], now: at(23, 45, day: 31), calendar: .newYork).map(\.title) == ["Tomorrow"])
    }
}
