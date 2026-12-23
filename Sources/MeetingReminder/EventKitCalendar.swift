import EventKit
import SwiftUI

/// The calendars on this Mac. An actor, so that a slow calendar never holds up the countdown.
actor EventKitCalendar: CalendarSource {
    private let store = EKEventStore()
    private var wasGranted = false

    nonisolated var access: CalendarAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        case .writeOnly: .addOnly
        case .restricted: .restricted
        default: .refused
        }
    }

    func askForAccess() async {
        await withCheckedContinuation { answered in
            store.requestFullAccessToEvents { _, _ in answered.resume() }
        }
    }

    func load(_ window: DateInterval, syncs: Bool) -> CalendarContents {
        guard access == .granted else {
            wasGranted = false
            return CalendarContents()
        }
        // A store that was made without access stays empty until it starts over.
        if !wasGranted { store.reset() }
        wasGranted = true
        if syncs { store.refreshSourcesIfNecessary() }

        let events = store.events(matching: store.predicateForEvents(withStart: window.start, end: window.end, calendars: nil))
        return CalendarContents(
            calendars: store.calendars(for: .event).map(MeetingCalendar.init).sorted { ($0.account, $0.name, $0.id) < ($1.account, $1.name, $1.id) },
            events: events.compactMap(CalendarEvent.init),
            hasAccount: store.sources.contains { [.calDAV, .exchange, .mobileMe].contains($0.sourceType) }
        )
    }
}

private extension CalendarEvent {
    init?(_ event: EKEvent) {
        // Nil while the event's calendar is being removed, whatever the header says.
        guard let calendar = event.calendar, let start = event.startDate, let end = event.endDate else { return nil }
        // Never read a participant's `url`. Exchange has people without one, and then it crashes the app.
        let people = event.attendees ?? []
        self.init(
            id: event.calendarItemExternalIdentifier ?? event.calendarItemIdentifier,
            title: event.title,
            start: start,
            end: end,
            calendar: MeetingCalendar(calendar),
            link: MeetingLink.find(location: event.location, url: event.url, notes: event.notes),
            hasOtherPeople: people.contains { !$0.isCurrentUser },
            isAllDay: event.isAllDay,
            isCancelled: event.status == .canceled,
            isDeclined: people.contains { $0.isCurrentUser && $0.participantStatus == .declined }
        )
    }
}

private extension MeetingCalendar {
    init(_ calendar: EKCalendar) {
        self.init(
            id: calendar.calendarIdentifier,
            name: calendar.title,
            account: calendar.source?.title ?? "",
            color: Color(nsColor: calendar.color ?? .systemBlue)
        )
    }
}
