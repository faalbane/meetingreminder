import Foundation

/// One occasion on which the bell rings.
enum MeetingAlert: Hashable, Sendable {
    /// Some minutes before a meeting or at its start. With another lead time it is another alert.
    case meeting(Meeting.ID, at: Date)
    /// Started by the person, to see what an alert is like. It belongs to no meeting.
    case preview
}

/// What the person has answered and joined, and how often each alert has rung.
struct AlertHistory {
    static let previewLength: TimeInterval = 30
    /// Someone who opens a call earlier than this is only trying the link, and still needs the alert.
    static let earliestJoin: TimeInterval = 15 * 60

    /// The calls the person has joined, and until when each of them is planned.
    private(set) var joined: [Meeting.ID: Date] = [:]
    private(set) var lastRing: (alert: MeetingAlert, time: Date)?
    private(set) var previewEnd: Date?
    /// The alerts of a meeting are answered up to this time, but not the ones still to come.
    private var answered: [Meeting.ID: Date] = [:]
    private var rings: [MeetingAlert: Int] = [:]

    func hasJoined(_ meeting: Meeting.ID) -> Bool { joined[meeting] != nil }

    func isAnswered(_ alert: MeetingAlert) -> Bool {
        switch alert {
        case .meeting(let meeting, let time): hasJoined(meeting) || answered[meeting].map { time <= $0 } == true
        case .preview: previewEnd == nil
        }
    }

    func rings(of alert: MeetingAlert) -> Int { rings[alert, default: 0] }

    /// The OK button.
    mutating func answer(_ alert: MeetingAlert) {
        switch alert {
        case .meeting(let meeting, let time): answered[meeting] = time
        case .preview: previewEnd = nil
        }
    }

    /// The button that opens the link. Only a link that leads into a call can say that the person is in it.
    mutating func join(_ meeting: Meeting, at now: Date) {
        previewEnd = nil
        answered[meeting.id] = now
        if meeting.link?.service != nil, now >= meeting.start - Self.earliestJoin {
            joined[meeting.id] = min(meeting.end, now + AlertPlan.longestCall)
        }
    }

    mutating func startPreview(at now: Date) {
        previewEnd = now + Self.previewLength
        rings[.preview] = nil
    }

    mutating func ring(_ alert: MeetingAlert, at now: Date) {
        rings[alert, default: 0] += 1
        lastRing = (alert, now)
        if alert != .preview { previewEnd = nil }
    }

    /// The app runs for months, so it lets go of meetings that are long over.
    mutating func forget(before date: Date) {
        joined = joined.filter { $0.value >= date }
        answered = answered.filter { $0.key.start >= date }
        rings = rings.filter { alert, _ in
            if case .meeting(let meeting, _) = alert { meeting.start >= date } else { true }
        }
    }
}
