import AppKit
import Combine
import EventKit

/// Watches the calendar and the clock, and rings when it is time. Everything on screen shows what this
/// says, and every button comes back here.
@MainActor
final class MeetingMonitor: ObservableObject {
    @Published private(set) var access: CalendarAccess
    /// Nil until the calendar has been read for the first time.
    @Published private(set) var contents: CalendarContents?
    @Published private(set) var meetings: [Meeting] = []
    @Published private(set) var plan = AlertPlan()
    @Published private(set) var now: Date
    /// Goes up with every ring. The pill shakes when it changes.
    @Published private(set) var rings = 0

    /// The countdowns somebody can see. The clock ticks only as often as these change.
    var visibleCountdowns: Set<Countdown.Style> = [] {
        didSet { if visibleCountdowns != oldValue { update() } }
    }
    private(set) var nextUpdate: Date?

    let preferences: Preferences
    private let calendar: any CalendarSource
    private let bell: any Bell
    private let microphone: any Microphone
    private let clock: () -> Date
    private let isScreenLocked: () -> Bool
    private let open: (Meeting) -> Void
    private var history: AlertHistory
    private var loading: Task<Void, Never>?
    private let timer = WakeTimer()
    private let slowCheck = WakeTimer()
    private var observers: Set<AnyCancellable> = []

    /// - Parameter open: opens the meeting's link.
    init(
        calendar: any CalendarSource, preferences: Preferences, bell: any Bell, microphone: any Microphone, history: AlertHistory = AlertHistory(),
        clock: @escaping () -> Date = { Date() }, isScreenLocked: @escaping () -> Bool = { ScreenLock.isLocked },
        open: @escaping (Meeting) -> Void
    ) {
        self.calendar = calendar
        self.preferences = preferences
        self.bell = bell
        self.microphone = microphone
        self.history = history
        self.clock = clock
        self.isScreenLocked = isScreenLocked
        self.open = open
        access = calendar.access
        now = clock()
    }

    var isAlerting: Bool { plan.alert != nil }

    /// Why there are no meetings. A Mac without an account is fine as long as there are some.
    var problem: CalendarProblem? {
        CalendarProblem(access: access) ?? (contents?.hasAccount == false && meetings.isEmpty ? .noAccount : nil)
    }

    var days: [Agenda.Day] { Agenda.days(of: meetings, now: now, calendar: .autoupdatingCurrent) }

    /// For the place of the next meeting when there is none. A conference that is on may still be in the list.
    var emptyTitle: String { days.isEmpty ? "No meetings" : "No other meetings" }

    // MARK: What the person does

    /// OK and Stop alert.
    func answer() {
        guard let alert = plan.alert else { return }
        history.answer(alert)
        bell.stop()
        update()
    }

    /// Opens the link and stops the alert of this meeting, wherever the button was.
    func join(_ meeting: Meeting) {
        history.join(meeting, at: clock())
        bell.stop()
        update()
        open(meeting)
    }

    func startPreview() {
        history.startPreview(at: clock())
        update()
    }

    /// For choosing one in Settings.
    func playSound() {
        if let sound = preferences.sound { bell.ring(sound) } else { bell.stop() }
    }

    func askForAccess() async {
        await calendar.askForAccess()
        await checkAccess()
    }

    // MARK: Watching

    func start() {
        func on(_ name: Notification.Name, from center: NotificationCenter = .default, _ run: @escaping @MainActor (MeetingMonitor) -> Void) -> AnyCancellable {
            center.publisher(for: name).receive(on: DispatchQueue.main).sink { [weak self] _ in
                MainActor.assumeIsolated { self.map(run) }
            }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        observers = [
            // Comes in bursts during a sync, and also when somebody changes the calendar permission.
            NotificationCenter.default.publisher(for: .EKEventStoreChanged).debounce(for: .seconds(0.5), scheduler: DispatchQueue.main)
                .sink { [weak self] _ in MainActor.assumeIsolated { self?.reload() } },
            preferences.objectWillChange.receive(on: DispatchQueue.main)
                .sink { [weak self] _ in MainActor.assumeIsolated { self?.sortOut() } },
            on(NSApplication.didBecomeActiveNotification) { monitor in Task { await monitor.checkAccess() } },
            on(NSWorkspace.didWakeNotification, from: workspace) { $0.reload(syncs: true) },
            on(.NSCalendarDayChanged) { $0.reload() },
            on(.NSSystemClockDidChange) { $0.reload() },
            on(.NSSystemTimeZoneDidChange) { $0.reload() },
            on(ScreenLock.didUnlock, from: DistributedNotificationCenter.default()) { $0.updateAfterUnlock() },
            on(NSWorkspace.sessionDidBecomeActiveNotification, from: workspace) { $0.updateAfterUnlock() },
        ]
        reload()
        checkAgainLater()
    }

    func reload(syncs: Bool = false) {
        loading?.cancel()
        loading = Task { await load(syncs: syncs) }
    }

    func load(syncs: Bool = false) async {
        let contents = await calendar.load(Agenda.window(from: clock(), calendar: .autoupdatingCurrent), syncs: syncs)
        guard !Task.isCancelled else { return }
        if access != calendar.access { access = calendar.access }
        self.contents = contents
        history.forget(before: clock() - 86400)
        sortOut()
    }

    private func checkAccess() async {
        if access != calendar.access { await load() }
    }

    /// In case macOS did not say that something has changed. More often after access was refused, because
    /// then the person may be in System Settings to give it.
    private func checkAgainLater() {
        let isWaiting = access == .refused || access == .addOnly
        slowCheck.schedule(after: isWaiting ? 30 : 300, leeway: 10) { [weak self] in
            guard let self else { return }
            reload(syncs: true)
            checkAgainLater()
        }
    }

    private func sortOut() {
        var sorted = Agenda.meetings(in: contents?.events ?? [], hiding: preferences.hiddenCalendars, onlyWithLinkOrPeople: preferences.onlyWithLinkOrPeople)
        for index in sorted.indices { sorted[index].isTitleHidden = !preferences.showsTitles }
        if sorted != meetings { meetings = sorted }
        update()
    }

    /// The news that the screen is unlocked can arrive a moment before `ScreenLock.isLocked` changes.
    private func updateAfterUnlock() {
        update()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            self?.update()
        }
    }

    /// Looks at the clock, rings if it is time, and sleeps until something can change.
    func update() {
        let now = clock()
        let isLocked = isScreenLocked()
        let plan = AlertPlan(
            for: meetings, rules: preferences.rules, history: history, isLocked: isLocked, isMicrophoneInUse: microphone.isInUse, now: now
        )
        if plan.ringsNow, let alert = plan.alert {
            history.ring(alert, at: now)
            rings += 1
            if !plan.isQuiet, let sound = preferences.sound { bell.ring(sound) }
        }
        if plan != self.plan { self.plan = plan }
        self.now = now

        var changes = [plan.nextChange]
        if let meeting = plan.meeting, !isLocked {
            changes += visibleCountdowns.map { Countdown(start: meeting.start, now: now).nextChange($0) }
        }
        nextUpdate = changes.compactMap { $0 }.min()
        if let nextUpdate {
            let mayRing = nextUpdate == plan.nextChange
            timer.schedule(after: nextUpdate.timeIntervalSince(now), leeway: mayRing ? 0 : 0.1) { [weak self] in self?.update() }
        } else {
            timer.cancel()
        }
    }
}
