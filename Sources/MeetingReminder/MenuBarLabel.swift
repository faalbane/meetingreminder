import Foundation

/// What the menu bar shows next to the clock.
struct MenuBarLabel: Equatable {
    let symbol: String
    let text: String
    /// For the tooltip and for VoiceOver.
    let description: String

    private static let longestTitle = 24

    init(plan: AlertPlan, now: Date, style: Preferences.MenuBarStyle) {
        symbol = plan.alert == nil ? "calendar" : "bell.fill"
        guard let meeting = plan.meeting else {
            text = ""
            description = NextUp.appName
            return
        }
        let countdown = Countdown(start: meeting.start, now: now)
        // Nothing counts the minutes while there is only an icon, so the tooltip must not either.
        description = "\(meeting.title), \(style == .icon ? countdown.spokenStart : countdown.spoken)"
        switch style {
        case .icon: text = ""
        case .countdownAndTitle where !meeting.isTitleHidden: text = "\(countdown.text(.menuBar)) \(meeting.title.shortened(to: Self.longestTitle))"
        case .countdown, .countdownAndTitle: text = countdown.text(.menuBar)
        }
    }
}

extension String {
    func shortened(to length: Int) -> String {
        count <= length ? self : prefix(length - 1).trimmingCharacters(in: .whitespaces) + "…"
    }
}
