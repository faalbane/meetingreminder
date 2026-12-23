import AppKit
import Combine

/// The icon in the menu bar, with the countdown next to it.
@MainActor
final class MenuBarItem: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let monitor: MeetingMonitor
    private let makeMenu: () -> MeetingMenu
    private var label: MenuBarLabel?
    private var changes: AnyCancellable?

    init(monitor: MeetingMonitor, makeMenu: @escaping () -> MeetingMenu) {
        self.monitor = monitor
        self.makeMenu = makeMenu
        super.init()
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        changes = monitor.objectWillChange.merge(with: monitor.preferences.objectWillChange).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.update() } }
        update()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // Without a countdown on the screen, the last look at the clock can be hours ago.
        monitor.update()
        menu.items = makeMenu().items
    }

    private func update() {
        let style = monitor.preferences.menuBarStyle
        if style == .icon { monitor.visibleCountdowns.remove(.menuBar) } else { monitor.visibleCountdowns.insert(.menuBar) }

        let label = MenuBarLabel(plan: monitor.plan, now: monitor.now, style: style)
        guard label != self.label, let button = item.button else { return }
        self.label = label
        button.image = NSImage(systemSymbolName: label.symbol, accessibilityDescription: nil)
        button.title = label.text
        button.toolTip = label.description
        button.setAccessibilityLabel(label.description)
    }
}
