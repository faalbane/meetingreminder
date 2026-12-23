#if DEBUG
import SwiftUI

extension Demo {
    /// Five minutes to ten, so that every picture says the same.
    static let shotTime = Calendar.current.startOfDay(for: Date()) + 9 * 3600 + 55 * 60 + 48

    /// Saves a picture of every window, in light and in dark, and quits.
    static func takeShots(of app: AppDelegate) {
        Task {
            do {
                try await takeShotOfAlert(app, as: "alert", size: CGSize(width: 560, height: 220))
                try await takeShotOfAlert(app, as: "alert-tall", size: CGSize(width: 600, height: 450))
                try await Shots.save(app.pill.panel, as: "countdown", dark: true)
                app.pill.openCard()
                // Somebody may be typing at this Mac.
                Focus.giveBack()
                // Only as tall as this day needs.
                app.pill.panel.grow(to: CGSize(width: PillController.cardWidth + 2 * PillController.margin, height: 505))
                for (look, dark) in [("light", false), ("dark", true)] {
                    try await Shots.save(app.pill.panel, as: "day-\(look)", dark: dark)
                    try await takeShotOfSettings(app, as: "settings-\(look)", dark: dark)
                    try await takeShotsOfWelcome(look, dark: dark)
                }
            } catch {
                print("Could not take the pictures: \(error)")
            }
            NSApp.terminate(nil)
        }
    }

    /// The pill in front of an evening sky, with its sparks standing still. In real life they fly in a
    /// window of their own.
    private static func takeShotOfAlert(_ app: AppDelegate, as name: String, size: CGSize) async throws {
        app.monitor.startPreview()
        var random = SystemRandomNumberGenerator()
        let sparks = Sparks.burst(using: &random)
        let sky = [Color(red: 0.16, green: 0.13, blue: 0.36), Color(red: 0.45, green: 0.24, blue: 0.42)]
        let window = NSWindow(contentRect: app.pill.panel.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.contentView = NSHostingView(rootView:
            PillView(monitor: app.monitor, preferences: app.monitor.preferences, pill: app.pill, showWelcome: {})
                .overlay { Sparks(sparks: sparks, elapsed: 0.4).padding(-Sparks.reach) }
                .offset(y: 30)
                .frame(width: size.width, height: size.height)
                .background(LinearGradient(colors: sky, startPoint: .top, endPoint: .bottom))
        )
        window.setContentSize(size)
        try await Shots.save(window, as: name, dark: true)
        window.close()
        app.monitor.answer()
    }

    private static func takeShotOfSettings(_ app: AppDelegate, as name: String, dark: Bool) async throws {
        app.settings.window.setContentSize(NSSize(width: SettingsView.width, height: 628))
        try await Shots.save(app.settings.window, as: name, dark: dark)
        app.settings.close()
    }

    private static func takeShotsOfWelcome(_ look: String, dark: Bool) async throws {
        let steps: [(String, StillCalendar)] = [
            ("welcome", StillCalendar(access: .notAsked)), ("welcome-ready", StillCalendar(access: .granted)),
            ("welcome-refused", StillCalendar(access: .refused)), ("welcome-no-account", StillCalendar(access: .granted, hasAccount: false)),
        ]
        for (name, calendar) in steps {
            let monitor = MeetingMonitor(
                calendar: calendar, preferences: Preferences(defaults: MemoryDefaults()), bell: SilentBell(), microphone: UnusedMicrophone(),
                clock: { shotTime }, open: { _ in }
            )
            await monitor.load()
            let window = HostWindow(title: "Welcome") { WelcomeSteps(monitor: monitor, close: {}).environment(\.controlActiveState, .key) }
            try await Shots.save(window.window, as: "\(name)-\(look)", dark: dark)
            window.close()
        }
    }
}

/// An empty calendar on a Mac where the person has answered the question in some way, or not yet.
private struct StillCalendar: CalendarSource {
    let access: CalendarAccess
    var hasAccount = true

    func askForAccess() async {}
    func load(_ window: DateInterval, syncs: Bool) async -> CalendarContents { CalendarContents(hasAccount: hasAccount) }
}
#endif
