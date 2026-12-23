import AppKit

/// A made-up day, for pictures and for App Review. It asks for no permission and saves nothing.
@MainActor
enum Demo {
    /// Started with `--alert`: the first meeting alerts right away, without a sound.
    static let startsWithAlert = CommandLine.arguments.contains("--alert")

    static func makeMonitor() -> MeetingMonitor {
        let clock = makeClock()
        let calendar = DemoCalendar(now: clock())
        var history = AlertHistory()
        if !startsWithAlert { history.answer(.meeting(calendar.standup, at: clock())) }
        return MeetingMonitor(
            calendar: calendar, preferences: Preferences(defaults: MemoryDefaults()), bell: makeBell(), microphone: UnusedMicrophone(),
            history: history, clock: clock, isScreenLocked: { false }, open: openService
        )
    }

    private static func makeBell() -> any Bell {
        #if DEBUG
        if Shots.folder != nil { return SilentBell() }
        #endif
        return startsWithAlert ? SilentBell() : SystemBell()
    }

    private static func makeClock() -> () -> Date {
        #if DEBUG
        if Shots.folder != nil { return { shotTime } }
        #endif
        return { Date() }
    }

    /// The meetings do not exist, so Join leads to the front page of the service.
    private static func openService(of meeting: Meeting) {
        guard let host = meeting.link?.url.host(), let page = URL(string: "https://\(host)") else { return }
        NSWorkspace.shared.open(page)
    }
}

struct DemoCalendar: CalendarSource {
    let access = CalendarAccess.granted
    let standup: Meeting.ID
    private let events: [CalendarEvent]

    private static let work = MeetingCalendar(id: "work", name: "Work", account: "Google", color: .blue)
    private static let clients = MeetingCalendar(id: "clients", name: "Clients", account: "Google", color: .orange)
    private static let personal = MeetingCalendar(id: "personal", name: "Personal", account: "iCloud", color: .green)

    init(now: Date, calendar: Calendar = .current) {
        func roundUp(_ time: Date, to minutes: Double) -> Date {
            Date(timeIntervalSinceReferenceDate: (time.timeIntervalSinceReferenceDate / (minutes * 60)).rounded(.up) * minutes * 60)
        }
        func event(_ title: String, _ start: Date, minutes: Double, on calendar: MeetingCalendar, link: String? = nil) -> CalendarEvent {
            CalendarEvent(
                id: title, title: title, start: start, end: start + minutes * 60, calendar: calendar,
                link: MeetingLink.find(location: link, url: nil, notes: nil), hasOtherPeople: true
            )
        }
        let first = roundUp(now + 4 * 60, to: 1)
        let later = roundUp(first + 30 * 60, to: 30)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now + 86400

        events = [
            event("Daily standup", first, minutes: 15, on: Self.work, link: "https://zoom.us/j/5550142236"),
            event("Design review", later + 30 * 60, minutes: 45, on: Self.work, link: "https://meet.google.com/abc-defg-hij"),
            event("Lunch with Theo", later + 2 * 3600, minutes: 60, on: Self.personal),
            event("Client call with Willow Books", later + 3.5 * 3600, minutes: 30, on: Self.clients, link: "https://teams.live.com/meet/5550142237"),
            event("One-on-one with Mara", later + 5 * 3600, minutes: 30, on: Self.work, link: "https://meet.google.com/klm-nopq-rst"),
            event("Sprint planning", tomorrow + 9.5 * 3600, minutes: 60, on: Self.work, link: "https://zoom.us/j/5550142238"),
            event("Contract with Willow Books", tomorrow + 14 * 3600, minutes: 30, on: Self.clients, link: "https://willowbooks.webex.com/meet/ines"),
        ]
        standup = Meeting.ID(event: events[0].id, start: first)
    }

    func askForAccess() async {}

    func load(_ window: DateInterval, syncs: Bool) async -> CalendarContents {
        CalendarContents(calendars: [Self.work, Self.clients, Self.personal], events: events.filter { window.start < $0.end && $0.start < window.end })
    }
}
