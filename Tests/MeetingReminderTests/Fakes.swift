import AppKit
@testable import MeetingReminder

/// A calendar that says what the test wants.
final class FakeCalendar: CalendarSource, @unchecked Sendable {
    var access: CalendarAccess
    var events: [CalendarEvent]
    var hasAccount = true
    /// What the person answers when macOS asks.
    var answer = CalendarAccess.granted

    init(_ events: [CalendarEvent] = [], access: CalendarAccess = .granted) {
        self.events = events
        self.access = access
    }

    func askForAccess() async { access = answer }

    func load(_ window: DateInterval, syncs: Bool) async -> CalendarContents {
        guard access == .granted else { return CalendarContents() }
        return CalendarContents(calendars: [.work, .home], events: events, hasAccount: hasAccount)
    }
}

@MainActor
final class FakeBell: Bell {
    private(set) var rung: [String] = []
    private(set) var isPlaying = false

    func ring(_ sound: String) {
        rung.append(sound)
        isPlaying = true
    }

    func stop() { isPlaying = false }
}

@MainActor
final class FakeMicrophone: Microphone {
    var isRunning = false
    private(set) var questions = 0

    var isInUse: Bool {
        questions += 1
        return isRunning
    }
}

/// A monitor in a Mac made of cardboard: nothing real is read, played or opened.
@MainActor
final class FakeMac {
    let calendar: FakeCalendar
    let preferences = Preferences(defaults: MemoryDefaults())
    let bell = FakeBell()
    let microphone = FakeMicrophone()
    var now: Date
    var isLocked = false
    /// How often the monitor has asked whether the screen is locked, which it does for every plan.
    private(set) var looks = 0
    private(set) var opened: [Meeting] = []
    private(set) lazy var monitor = MeetingMonitor(
        calendar: calendar, preferences: preferences, bell: bell, microphone: microphone,
        clock: { [unowned self] in now }, isScreenLocked: { [unowned self] in look() }, open: { [unowned self] in opened.append($0) }
    )

    init(_ calendar: FakeCalendar, at time: Date) {
        self.calendar = calendar
        now = time
    }

    private func look() -> Bool {
        looks += 1
        return isLocked
    }

    /// Lets the time jump, and looks at the calendar again as after waking up.
    func wake(at time: Date) async {
        now = time
        await monitor.load()
    }

    func menu(isCountdownShown: Bool = true, openCard: @escaping @MainActor () -> Void = {}) -> [NSMenuItem] {
        MeetingMenu(monitor: monitor, isCountdownShown: isCountdownShown, toggleCountdown: {}, openCard: openCard, showSettings: {}, showWelcome: {}).items
    }
}
