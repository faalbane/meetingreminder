import SwiftUI

/// The first launch: what the app does, then the question from macOS, then how it went.
struct WelcomeSteps: View {
    @ObservedObject var monitor: MeetingMonitor
    let close: () -> Void

    var body: some View {
        switch CalendarProblem(access: monitor.access) {
        case .notAsked:
            WelcomeView(
                title: "Never miss the start of a meeting",
                points: [
                    .init(symbol: "timer", title: "A countdown to your next meeting", text: "In the menu bar and in a small floating window."),
                    .init(symbol: "bell", title: "A bell before it starts", text: "Then one click opens the call in Zoom, Meet, Teams and others."),
                    .init(symbol: "lock", title: "Your calendar stays on this Mac", text: "Nothing about your meetings is sent anywhere."),
                ],
                button: "Allow calendar access",
                start: { Task { await monitor.askForAccess() } },
                extra: {}
            )
        case nil:
            WelcomeView(title: monitor.problem == nil ? "You are all set" : "Almost there", points: afterwards(), button: "Done", start: close) {
                VStack(alignment: .leading, spacing: 12) {
                    if let problem = monitor.problem, let button = problem.button {
                        Button(button) { problem.fix(showWelcome: {}) }
                    }
                    OpenAtLogin()
                }
            }
        case let problem?:
            WelcomeView(
                title: problem.title,
                points: [.init(symbol: "calendar.badge.exclamationmark", title: "Without it there is no countdown", text: problem.text)],
                button: problem.button ?? "Close",
                start: { if problem.button == nil { close() } else { problem.fix(showWelcome: {}) } },
                extra: {}
            )
        }
    }

    private func afterwards<Extra>() -> [WelcomeView<Extra>.Point] {
        let place = WelcomeView<Extra>.Point(
            symbol: "menubar.rectangle", title: "The countdown is in the menu bar",
            text: "Also at the bottom right of your screen. Click it there to see today and tomorrow."
        )
        if let problem = monitor.problem {
            return [.init(symbol: "person.crop.circle.badge.plus", title: problem.title, text: problem.text), place]
        }
        return [place, .init(symbol: "gearshape", title: "Change it in Settings", text: "The sound, how early it rings and which calendars count.")]
    }
}
