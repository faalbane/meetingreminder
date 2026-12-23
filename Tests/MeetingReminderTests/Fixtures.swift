import Foundation
@testable import MeetingReminder

extension Calendar {
    static let newYork: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()
}

/// A time on Wednesday 14 October 2026 in New York, or on another day of that month.
func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, day: Int = 14, month: Int = 10) -> Date {
    Calendar.newYork.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute, second: second))!
}

extension MeetingCalendar {
    static let work = MeetingCalendar(id: "work", name: "Work", account: "Acme", color: .blue)
    static let home = MeetingCalendar(id: "home", name: "Home", account: "iCloud", color: .green)
}

extension CalendarEvent {
    static func test(
        _ title: String, _ start: Date, minutes: Double = 30, on calendar: MeetingCalendar = .work, link: String? = nil, people: Bool = false
    ) -> CalendarEvent {
        CalendarEvent(
            id: title, title: title, start: start, end: start + minutes * 60, calendar: calendar,
            link: link.flatMap(URL.init(string:)).flatMap(MeetingLink.init), hasOtherPeople: people
        )
    }
}

extension Meeting {
    static func test(_ title: String, _ start: Date, minutes: Double = 30, link: String? = "https://zoom.us/j/1", people: Bool = false) -> Meeting {
        Agenda.meetings(in: [.test(title, start, minutes: minutes, link: link, people: people)], hiding: [], onlyWithLinkOrPeople: false)[0]
    }
}

/// Lives through a stretch of time the way the app does: make a plan, ring when it says so, and look
/// again only when it can have changed.
struct Simulation {
    struct Ring: Equatable {
        let title: String
        let time: Date
        var isQuiet = false
    }

    var meetings: [Meeting] { didSet { look() } }
    var rules = AlertRules() { didSet { look() } }
    var isLocked = false { didSet { look() } }
    var isMicrophoneInUse = false { didSet { look() } }
    private(set) var history = AlertHistory()
    private(set) var now: Date
    private(set) var plan = AlertPlan()
    private(set) var rings: [Ring] = []

    init(_ meetings: [Meeting], from start: Date) {
        self.meetings = meetings.sorted { $0.start < $1.start }
        now = start
        look()
    }

    /// The same Mac, which has been asleep until this time.
    func wakingUp(at time: Date) -> Simulation {
        var later = self
        later.now = time
        later.look()
        return later
    }

    mutating func run(until end: Date) {
        while let next = plan.nextChange, next <= end {
            now = next
            look()
        }
        now = end
        look()
    }

    /// The OK button.
    mutating func ok() {
        plan.alert.map { history.answer($0) }
        look()
    }

    mutating func join(_ meeting: Meeting) {
        history.join(meeting, at: now)
        look()
    }

    mutating func preview() {
        history.startPreview(at: now)
        look()
    }

    private mutating func look() {
        plan = AlertPlan(for: meetings, rules: rules, history: history, isLocked: isLocked, isMicrophoneInUse: isMicrophoneInUse, now: now)
        guard plan.ringsNow, let alert = plan.alert else { return }
        history.ring(alert, at: now)
        rings.append(Ring(title: alert == .preview ? "Preview" : plan.meeting?.title ?? "", time: now, isQuiet: plan.isQuiet))
    }
}
