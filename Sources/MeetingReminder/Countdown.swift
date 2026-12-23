import Foundation

/// The time left until a meeting, in words, and when those words change.
struct Countdown {
    enum Style {
        /// Counts the seconds of the last hour.
        case pill
        case menuBar
    }

    enum Urgency {
        case calm, soon, now
    }

    /// Further ahead than this, the day says more than a number of hours.
    private static let countsFrom: TimeInterval = 12 * 3600

    let start: Date
    let now: Date
    var calendar = Calendar.autoupdatingCurrent

    var isCounting: Bool { left <= Self.countsFrom }
    var isInLastHour: Bool { left > 0 && secondsLeft < 3600 }

    /// Someone who is five minutes late knows, and does not need the alarming color any more.
    var urgency: Urgency {
        switch left {
        case ...(-5 * 60): .calm
        case ...(2 * 60): .now
        case ...(10 * 60): .soon
        default: .calm
        }
    }

    private var left: TimeInterval { start.timeIntervalSince(now) }
    private var secondsLeft: Int { Int(left.rounded(.up)) }
    private var minutesLeft: Int { Int((left / 60).rounded(.up)) }
    private var minutesSince: Int { Int(-left / 60) }

    func text(_ style: Style) -> String {
        guard isCounting else {
            if style == .menuBar { return format.weekday().hour().minute().format(start) }
            return calendar.isDate(start, inSameDayAs: now) ? "Today" : "Tomorrow"
        }
        if left <= 0 { return minutesSince == 0 ? "Now" : "\(Self.short(minutesSince)) ago" }
        if style == .pill, isInLastHour { return String(format: "%d:%02d", secondsLeft / 60, secondsLeft % 60) }
        return Self.short(minutesLeft)
    }

    /// For VoiceOver, which should not read out seconds.
    var spoken: String {
        guard isCounting else { return spokenStart }
        if left > 0 { return "starts in \(Self.long(minutesLeft))" }
        return minutesSince == 0 ? "starts now" : "started \(Self.long(minutesSince)) ago"
    }

    /// The same without counting, for a place that nobody keeps up to date.
    var spokenStart: String {
        let isToday = calendar.isDate(start, inSameDayAs: now)
        let time = isToday ? "at \(format.hour().minute().format(start))" : format.weekday(.wide).hour().minute().format(start)
        return "\(left > 0 ? "starts" : "started") \(time)"
    }

    /// When the text next says something else.
    func nextChange(_ style: Style) -> Date {
        guard isCounting else { return start - Self.countsFrom }
        guard left > 0 else { return start + Double(minutesSince + 1) * 60 }
        if style == .pill, isInLastHour { return start - Double(secondsLeft - 1) }
        let next = Double(minutesLeft - 1) * 60
        // Below an hour the pill goes on in seconds.
        return start - (style == .pill && next < 3600 ? 3599 : next)
    }

    private var format: Date.FormatStyle {
        Date.FormatStyle(locale: calendar.locale ?? .autoupdatingCurrent, calendar: calendar, timeZone: calendar.timeZone)
    }

    private static func short(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }

    private static func long(_ minutes: Int) -> String {
        func count(_ number: Int, _ word: String) -> String { "\(number) \(word)\(number == 1 ? "" : "s")" }
        if minutes < 60 { return count(minutes, "minute") }
        let hours = count(minutes / 60, "hour")
        return minutes % 60 == 0 ? hours : "\(hours) and \(count(minutes % 60, "minute"))"
    }
}
