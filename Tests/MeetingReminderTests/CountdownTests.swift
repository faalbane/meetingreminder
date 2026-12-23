import Foundation
import Testing
@testable import MeetingReminder

@Suite struct CountdownTests {
    private func countdown(_ secondsLeft: Double, to start: Date = at(20)) -> Countdown {
        Countdown(start: start, now: start - secondsLeft, calendar: .newYork)
    }

    @Test(arguments: [
        (3 * 3600 + 300, "3h 5m", "3h 5m"), (3601, "1h 1m", "1h 1m"), (3600, "1h 0m", "1h 0m"), (3599, "59:59", "1h 0m"),
        (252, "4:12", "5m"), (240, "4:00", "4m"), (59.4, "1:00", "1m"), (9, "0:09", "1m"),
        (0, "Now", "Now"), (-59, "Now", "Now"), (-60, "1m ago", "1m ago"), (-3900, "1h 5m ago", "1h 5m ago"), (-93_600, "26h 0m ago", "26h 0m ago"),
    ] as [(Double, String, String)])
    func says(secondsLeft: Double, pill: String, menuBar: String) {
        #expect(countdown(secondsLeft).text(.pill) == pill)
        #expect(countdown(secondsLeft).text(.menuBar) == menuBar)
    }

    @Test func isUrgentOnlyAroundTheStart() {
        #expect([3600, 601, 600, 121, 120, 0, -299, -300, -3600].map { countdown($0).urgency } == [.calm, .calm, .soon, .soon, .now, .now, .now, .calm, .calm])
    }

    @Test func farAheadTheDaySaysMoreThanTheHours() {
        #expect(countdown(16 * 3600, to: at(9, day: 15)).text(.pill) == "Tomorrow")
        #expect(countdown(14 * 3600, to: at(15)).text(.pill) == "Today")
        #expect(countdown(16 * 3600, to: at(9, 30, day: 15)).text(.menuBar).filter { !$0.isWhitespace } == "Thu9:30AM")
    }

    @Test func followsTheClockThePersonHasSet() {
        var german = Calendar.newYork
        german.locale = Locale(identifier: "de_DE")
        #expect(Countdown(start: at(16, day: 15), now: at(1), calendar: german).text(.menuBar).contains("16:00"))
    }

    @Test func countsRealHoursWhenTheClocksChange() {
        #expect(Countdown(start: at(4, day: 8, month: 3), now: at(1, day: 8, month: 3), calendar: .newYork).text(.pill) == "2h 0m")
        #expect(Countdown(start: at(4, day: 1, month: 11), now: at(0, day: 1, month: 11), calendar: .newYork).text(.pill) == "5h 0m")
    }

    @Test func speaksInWholeMinutes() {
        #expect(countdown(252).spoken == "starts in 5 minutes")
        #expect(countdown(60).spoken == "starts in 1 minute")
        #expect(countdown(3660).spoken == "starts in 1 hour and 1 minute")
        #expect(countdown(7200).spoken == "starts in 2 hours")
        #expect(countdown(0).spoken == "starts now")
        #expect(countdown(-120).spoken == "started 2 minutes ago")
        #expect(countdown(20 * 3600, to: at(9, day: 15)).spoken.hasPrefix("starts Thursday"))
        #expect(countdown(252).spokenStart.hasPrefix("starts at 8:00") && countdown(-120).spokenStart.hasPrefix("started at 8:00"))
    }

    /// The app wakes up only at `nextChange`. Too late and the countdown is wrong, too early and it
    /// wastes the battery.
    @Test(arguments: [Countdown.Style.pill, .menuBar])
    func theTextChangesExactlyWhenItSaysItWill(style: Countdown.Style) {
        for left in stride(from: 13.0 * 3600, to: -2 * 3600, by: -61.7) {
            let before = countdown(left)
            let change = before.nextChange(style)
            #expect(change > before.now)
            let justBefore = Countdown(start: before.start, now: max(before.now, change - 0.01), calendar: .newYork)
            #expect(justBefore.text(style) == before.text(style))
            #expect(Countdown(start: before.start, now: change, calendar: .newYork).text(style) != before.text(style))
        }
    }
}
