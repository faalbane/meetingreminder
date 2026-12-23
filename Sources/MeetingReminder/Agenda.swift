import Foundation

/// What one entry in the calendar says, before we know whether it is a meeting to show.
struct CalendarEvent: Sendable {
    let id: String
    let title: String?
    let start: Date
    let end: Date
    let calendar: MeetingCalendar
    var link: MeetingLink?
    var hasOtherPeople = false
    var isAllDay = false
    var isCancelled = false
    var isDeclined = false
}

/// Turns calendar entries into the meetings of today and tomorrow.
enum Agenda {
    struct Day: Identifiable, Equatable {
        let title: String
        let start: Date
        let meetings: [Meeting]
        var id: Date { start }
    }

    /// From now until the end of tomorrow. A day can have 23 or 25 hours, so the calendar has to count.
    static func window(from now: Date, calendar: Calendar) -> DateInterval {
        let today = calendar.startOfDay(for: now)
        return DateInterval(start: now, end: calendar.date(byAdding: .day, value: 2, to: today) ?? today + 2 * 86400)
    }

    static func meetings(in events: [CalendarEvent], hiding calendars: Set<String>, onlyWithLinkOrPeople: Bool) -> [Meeting] {
        var meetings: [Meeting.ID: Meeting] = [:]
        for event in events where !event.isAllDay && !event.isCancelled && !event.isDeclined && !calendars.contains(event.calendar.id) {
            guard !onlyWithLinkOrPeople || event.link != nil || event.hasOtherPeople else { continue }
            let meeting = Meeting(event)
            if let copy = meetings[meeting.id], isBetter(copy, than: meeting) { continue }
            meetings[meeting.id] = meeting
        }
        return meetings.values.sorted(by: comesFirst)
    }

    /// Today and tomorrow, each only when something is left on it.
    static func days(of meetings: [Meeting], now: Date, calendar: Calendar) -> [Day] {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today + 86400
        let left = meetings.filter { now < $0.end }
        return [
            Day(title: "Today", start: today, meetings: left.filter { $0.start < tomorrow }),
            Day(title: "Tomorrow", start: tomorrow, meetings: left.filter { $0.start >= tomorrow }),
        ].filter { !$0.meetings.isEmpty }
    }

    /// Of two copies of a meeting, the one with a link. Otherwise always the same one, whatever order
    /// they come in, so that the color does not change with every sync.
    private static func isBetter(_ copy: Meeting, than other: Meeting) -> Bool {
        if (copy.link == nil) != (other.link == nil) { return copy.link != nil }
        return copy.calendar.id < other.calendar.id
    }

    /// By start. Of two meetings at the same time, the call comes first.
    private static func comesFirst(_ a: Meeting, _ b: Meeting) -> Bool {
        if a.start != b.start { return a.start < b.start }
        if (a.link?.service == nil) != (b.link?.service == nil) { return a.link?.service != nil }
        return (a.fullTitle, a.id.event) < (b.fullTitle, b.id.event)
    }
}

private extension Meeting {
    init(_ event: CalendarEvent) {
        let title = (event.title ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        self.init(
            id: ID(event: event.id, start: event.start),
            fullTitle: title.isEmpty ? "Untitled meeting" : title,
            // An entry without a length would be over before it could ring at its start.
            end: max(event.end, event.start + 60),
            calendar: event.calendar,
            link: event.link,
            hasOtherPeople: event.hasOtherPeople
        )
    }
}
