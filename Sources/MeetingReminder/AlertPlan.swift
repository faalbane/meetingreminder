import Foundation

/// When to ring, as chosen in Settings.
struct AlertRules: Equatable, Sendable {
    var leadMinutes = 5
    var ringsAtStart = true
    var repeatsUntilAnswered = false
    var isQuietInMeetings = true

    func leadTime(of meeting: Meeting) -> Date {
        meeting.start - Double(leadMinutes) * 60
    }

    /// When the alert that a meeting has at this moment was due, answered or not.
    func alertTime(of meeting: Meeting, at now: Date) -> Date? {
        guard now >= leadTime(of: meeting), now < meeting.start + AlertPlan.lateLimit else { return nil }
        return ringsAtStart && now >= meeting.start ? meeting.start : leadTime(of: meeting)
    }
}

/// Which meeting to show and whether to ring. Worked out anew from the facts every time, without a
/// clock, a calendar or a sound of its own.
struct AlertPlan: Equatable {
    static let ringsPerAlert = 3
    static let ringInterval: TimeInterval = 3
    /// A Mac that wakes up after the start still alerts for this long.
    static let lateLimit: TimeInterval = 10 * 60
    /// An entry with people that is longer than this, like a day in the office, does not mean that one is
    /// talking to them all the time.
    static let longestMeeting: TimeInterval = 4 * 3600
    /// Nobody is in one call for longer than this, not even at a conference of three days.
    static let longestCall: TimeInterval = 12 * 3600
    /// How long a call can go on after its planned end.
    static let longestOverrun: TimeInterval = 2 * 3600

    /// The meeting on the pill.
    private(set) var meeting: Meeting?
    /// The alert that waits for an answer.
    private(set) var alert: MeetingAlert?
    /// Whether it is time for a ring, with its shake and sparks.
    private(set) var ringsNow = false
    /// Whether that ring makes no sound, because another meeting is on.
    private(set) var isQuiet = false
    /// The next time at which any of this can change by itself.
    private(set) var nextChange: Date?

    init() {}

    /// - Parameters:
    ///   - meetings: in the order of `Agenda.meetings`.
    ///   - isMicrophoneInUse: only asked for a ring during a call that runs over.
    init(
        for meetings: [Meeting], rules: AlertRules, history: AlertHistory, isLocked: Bool, isMicrophoneInUse: @autoclosure () -> Bool, now: Date
    ) {
        let current = meetings.filter { now < $0.end }
        let open = current.compactMap { meeting in
            rules.alertTime(of: meeting, at: now).map { (meeting: meeting, time: $0, alert: MeetingAlert.meeting(meeting.id, at: $0)) }
        }.filter { !history.isAnswered($0.alert) }

        // Alerts take turns, three rings each. So the second of two meetings at the same time rings too,
        // and one that has just come up does not have to wait for an older one.
        func canRing(_ alert: MeetingAlert) -> Bool {
            rules.repeatsUntilAnswered || history.rings(of: alert) < Self.ringsPerAlert
        }
        let ringing = open.filter { canRing($0.alert) }.min { a, b in
            let turns = (history.rings(of: a.alert) / Self.ringsPerAlert, history.rings(of: b.alert) / Self.ringsPerAlert)
            return turns.0 == turns.1 ? a.time > b.time : turns.0 < turns.1
        }
        let shown = ringing ?? open.first { $0.alert == history.lastRing?.alert } ?? open.last
        let isPreviewing = shown == nil && history.previewEnd.map { now < $0 } == true

        meeting = shown?.meeting ?? Self.resting(current, rules, history, now)
        alert = shown?.alert ?? (isPreviewing ? .preview : nil)

        var changes = current.flatMap { [rules.leadTime(of: $0), $0.start, $0.start + Self.lateLimit, $0.end] }
        if isPreviewing, let end = history.previewEnd { changes.append(end) }
        // While the screen is locked the rings wait. Unlocking makes a new plan.
        if let alert, canRing(alert), !isLocked {
            // The distance also works when the clock has been set back since the last ring.
            let wait = history.lastRing.map { Self.ringInterval - abs(now.timeIntervalSince($0.time)) } ?? 0
            ringsNow = wait <= 0
            changes.append(now + (ringsNow ? Self.ringInterval : wait))
        }
        nextChange = changes.filter { $0 > now }.min()

        if ringsNow, rules.isQuietInMeetings, let shown {
            isQuiet = Self.isInMeeting(besides: shown.meeting, current, history, now)
                || (Self.mayRunOver(besides: shown.meeting, history, now) && isMicrophoneInUse())
        }
    }

    /// What the pill shows while nothing alerts: the latest meeting that has come up, until it has started
    /// and there is no more use for its Join button, and then the next one.
    private static func resting(_ current: [Meeting], _ rules: AlertRules, _ history: AlertHistory, _ now: Date) -> Meeting? {
        // A conference that has begun would hide the meetings of all its days.
        let meetings = current.filter { now < $0.start || $0.duration < longestCall }
        let up = meetings.filter { now >= rules.leadTime(of: $0) }
        return up.first { meeting in
            meeting.start == up.last?.start &&
                (now < meeting.start || (meeting.link != nil && !history.hasJoined(meeting.id)))
        } ?? meetings.first { now < $0.start } ?? up.last
    }

    /// Whether the person is in a call or with other people already. A meeting at the same time only
    /// counts once they have joined it, or the two would silence each other.
    private static func isInMeeting(besides meeting: Meeting, _ current: [Meeting], _ history: AlertHistory, _ now: Date) -> Bool {
        current.contains { other in
            guard other.id != meeting.id else { return false }
            if let end = history.joined[other.id], now < end { return true }
            return other.isWithOthers && other.duration <= longestMeeting && other.start < meeting.start && now >= other.start
        }
    }

    /// Whether the person has joined a call that can still be going on, although it should be over. Only
    /// then does the microphone say something, because some people have one that is always on.
    private static func mayRunOver(besides meeting: Meeting, _ history: AlertHistory, _ now: Date) -> Bool {
        history.joined.contains { $0.key != meeting.id && now < $0.value + longestOverrun }
    }
}
