import Foundation

/// Where events come from: the calendars on this Mac, or made-up ones for the demo and the tests.
protocol CalendarSource: Sendable {
    var access: CalendarAccess { get }
    /// Lets macOS ask the person. Only the button in the welcome window may lead here.
    func askForAccess() async
    /// - Parameter syncs: whether macOS should also look for news on the calendar's server.
    func load(_ window: DateInterval, syncs: Bool) async -> CalendarContents
}

enum CalendarAccess: Sendable {
    case notAsked, granted, refused
    /// The person chose "Add Only" in System Settings, so the app may write events but not read them.
    case addOnly
    /// A company or school manages this Mac and does not allow it.
    case restricted
}

struct CalendarContents: Sendable {
    var calendars: [MeetingCalendar] = []
    var events: [CalendarEvent] = []
    /// False on a Mac with only the calendars it came with, which stay empty for most people.
    var hasAccount = true
}
