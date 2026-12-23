import Combine
import SwiftUI

/// The floating countdown: when it is there, when its card is open, and its sparks.
@MainActor
final class PillController: ObservableObject {
    static let height: CGFloat = 50
    static let cardWidth: CGFloat = 368
    private static let smallWidth: CGFloat = 320
    /// Around the pill and the card, for their shadow and for the shake.
    static let margin: CGFloat = 16

    @Published private(set) var isCardOpen = false

    /// The pill is as wide as the card while that is open.
    var width: CGFloat { isCardOpen ? Self.cardWidth : Self.smallWidth }

    let panel: FloatingPanel
    private let monitor: MeetingMonitor
    private let sparks = SparksWindow()
    private var observers: Set<AnyCancellable> = []

    init(monitor: MeetingMonitor, showSettings: @escaping () -> Void, showWelcome: @escaping () -> Void) {
        self.monitor = monitor
        let room = CGSize(width: Self.smallWidth + 2 * Self.margin, height: Self.height + 2 * Self.margin)
        panel = FloatingPanel(name: "pill", size: room, corner: .bottomRight, margin: 0, defaults: monitor.preferences.defaults)
        panel.title = "Meeting countdown"
        // The app hides itself to give the keyboard back, but the countdown stays.
        panel.canHide = false
        panel.setContent(FloatingView(
            monitor: monitor, preferences: monitor.preferences, pill: self, panel: panel, showSettings: showSettings, showWelcome: showWelcome
        ))
    }

    /// Follows the monitor from now on.
    func start() {
        let isSeen = NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification, object: panel).map { _ in }
        monitor.objectWillChange.merge(with: monitor.preferences.objectWillChange, panel.objectWillChange).merge(with: isSeen)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in MainActor.assumeIsolated { self?.update() } }
            .store(in: &observers)
        monitor.$rings.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.throwSparks() } }
            .store(in: &observers)
        monitor.$plan.map(\.alert).removeDuplicates().filter { $0 != nil }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.announce() } }
            .store(in: &observers)
        update()
    }

    /// Whether the person wants the pill to be there all the time. Remembered between launches.
    var isShown: Bool {
        get { panel.isShown }
        set {
            objectWillChange.send()
            panel.isShown = newValue
            if !newValue { closeCard() }
        }
    }

    /// A hidden pill comes out for an alert or for its card, and goes away again after that.
    static func isWanted(isShown: Bool, isAlerting: Bool, isCardOpen: Bool, access: CalendarAccess, isLoaded: Bool) -> Bool {
        isAlerting || isCardOpen || (isShown && isLoaded && access != .notAsked)
    }

    func toggleCard() {
        if isCardOpen { closeCard() } else { openCard() }
    }

    func openCard() {
        panel.grow(to: CGSize(width: Self.cardWidth + 2 * Self.margin, height: 540))
        withAnimation(Self.animation) { isCardOpen = true }
        update()
        // Without the keyboard, Escape would not arrive.
        panel.makeKey()
    }

    func closeCard() {
        guard isCardOpen else { return }
        withAnimation(Self.animation) {
            isCardOpen = false
        } completion: { [self] in
            guard !isCardOpen else { return }
            panel.grow(to: nil)
            update()
            Focus.giveBack()
        }
    }

    /// The card would be in the way of the call.
    func join(_ meeting: Meeting) {
        closeCard()
        monitor.join(meeting)
    }

    private static var animation: Animation? {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .spring(duration: 0.28, bounce: 0.12)
    }

    private func update() {
        let isOverFullScreen = monitor.preferences.showsOverFullScreenApps
        if isOverFullScreen != panel.showsOverFullScreenApps { panel.showsOverFullScreenApps = isOverFullScreen }

        let isWanted = Self.isWanted(
            isShown: isShown, isAlerting: monitor.isAlerting, isCardOpen: isCardOpen, access: monitor.access, isLoaded: monitor.contents != nil
        )
        if isWanted != panel.isVisible {
            if isWanted { panel.orderFrontRegardless() } else { panel.orderOut(nil) }
        }
        // Not behind another app's full-screen window either, or while the display sleeps.
        let isSeen = isWanted && panel.occlusionState.contains(.visible)
        if isSeen { monitor.visibleCountdowns.insert(.pill) } else { monitor.visibleCountdowns.remove(.pill) }
    }

    /// For people who cannot see the pill light up.
    private func announce() {
        let label = MenuBarLabel(plan: monitor.plan, now: monitor.now, style: .countdown)
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: label.description, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    private func throwSparks() {
        guard monitor.preferences.shakes, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, panel.isVisible else { return }
        let area = panel.frame.insetBy(dx: Self.margin, dy: Self.margin)
        let isLeft = panel.anchor == .bottomLeft || panel.anchor == .topLeft
        let isLow = panel.anchor == .bottomLeft || panel.anchor == .bottomRight
        sparks.burst(around: CGRect(
            x: isLeft ? area.minX : area.maxX - width,
            y: isLow ? area.minY : area.maxY - Self.height,
            width: width, height: Self.height
        ), over: panel)
    }
}
