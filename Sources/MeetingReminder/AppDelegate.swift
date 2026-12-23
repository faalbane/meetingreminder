import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor: MeetingMonitor
    private(set) lazy var pill: PillController = PillController(
        monitor: monitor, showSettings: { [unowned self] in settings.show() }, showWelcome: { [unowned self] in welcome.show() }
    )
    private(set) lazy var settings: HostWindow = makeSettings()
    private(set) lazy var welcome: HostWindow = HostWindow(title: "Welcome") {
        WelcomeSteps(monitor: monitor, close: { [unowned self] in welcome.close() })
    }
    private var menuBar: MenuBarItem?
    private var closing: AnyCancellable?

    override init() {
        monitor = NextUp.isDemo ? Demo.makeMonitor() : Self.makeMonitor()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !SingleInstance.handOver() else { return NSApp.terminate(nil) }
        NextUpMenu.installMainMenu(settings: { [unowned self] in settings.show() })
        menuBar = MenuBarItem(monitor: monitor) { [unowned self] in menu }
        closing = NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)
            .filter { ($0.object as? NSWindow)?.styleMask.contains(.titled) == true }
            .receive(on: DispatchQueue.main)
            .sink { _ in MainActor.assumeIsolated(Focus.giveBack) }
        pill.start()
        monitor.start()
        if monitor.access == .notAsked { welcome.show() }
        #if DEBUG
        if Shots.folder != nil { Demo.takeShots(of: self) }
        #endif
    }

    /// Opening the app again is what people do when they cannot find it.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        (monitor.access == .notAsked ? welcome : settings).show()
        return false
    }

    var menu: MeetingMenu {
        MeetingMenu(
            monitor: monitor, isCountdownShown: pill.isShown, toggleCountdown: { [unowned self] in pill.isShown.toggle() },
            openCard: { [unowned self] in pill.openCard() },
            showSettings: { [unowned self] in settings.show() }, showWelcome: { [unowned self] in welcome.show() }
        )
    }

    private func makeSettings() -> HostWindow {
        let settings = HostWindow(title: "Meeting Reminder Settings") {
            SettingsView(monitor: monitor, preferences: monitor.preferences, pill: pill, showWelcome: { [unowned self] in welcome.show() })
        }
        settings.window.styleMask.insert(.resizable)
        settings.window.setContentSize(NSSize(width: SettingsView.width, height: 660))
        settings.window.center()
        return settings
    }

    private static func makeMonitor() -> MeetingMonitor {
        LegacySettings.adopt(from: "com.local.MeetingReminder")
        let preferences = Preferences(defaults: .standard)
        return MeetingMonitor(
            calendar: EventKitCalendar(), preferences: preferences, bell: SystemBell(), microphone: SystemMicrophone()
        ) { meeting in
            guard let link = meeting.link else { return }
            NSWorkspace.shared.open(link.url)
            if preferences.preparesMeetingLens { MeetingLens.prepare(for: meeting) }
        }
    }
}
