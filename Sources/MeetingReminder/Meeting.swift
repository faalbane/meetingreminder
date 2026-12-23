import SwiftUI

/// A meeting as the app shows it.
struct Meeting: Identifiable, Hashable, Sendable {
    /// The same on every calendar that has the meeting, and after a sync. A meeting that is moved gets
    /// a new one, so it alerts again.
    struct ID: Hashable, Sendable {
        let event: String
        let start: Date
    }

    let id: ID
    /// What the calendar says. Whatever can be seen or heard uses `title`.
    let fullTitle: String
    var isTitleHidden = false
    let end: Date
    let calendar: MeetingCalendar
    let link: MeetingLink?
    let hasOtherPeople: Bool

    var title: String { isTitleHidden ? "Meeting" : fullTitle }
    var start: Date { id.start }
    var startTime: String { start.formatted(date: .omitted, time: .shortened) }
    var duration: TimeInterval { end.timeIntervalSince(start) }

    /// Unlike lunch or an hour of focus time.
    var isWithOthers: Bool { hasOtherPeople || link?.service != nil }
}

struct MeetingCalendar: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let account: String
    let color: Color
}
