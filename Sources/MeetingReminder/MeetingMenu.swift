import AppKit

/// The items of the menu bar menu.
@MainActor
struct MeetingMenu {
    let monitor: MeetingMonitor
    let isCountdownShown: Bool
    let toggleCountdown: @MainActor () -> Void
    let openCard: @MainActor () -> Void
    let showSettings: @MainActor () -> Void
    let showWelcome: @MainActor () -> Void

    /// A calendar title can be a whole paragraph, and the menu would be as wide.
    private static let longestTitle = 50
    private static let font = NSFont.menuFont(ofSize: 0)

    var items: [NSMenuItem] {
        let timeWidth = monitor.meetings.timeWidth(in: Self.font)
        let days = monitor.days.map { day in
            [.sectionHeader(title: day.title)] + day.meetings.map { row(for: $0, timeWidth: timeWidth) }
        }
        let groups = [alert, next] + days + [actions]
        return groups.filter { !$0.isEmpty }.flatMap { $0 + [.separator()] } + NextUpMenu.closingItems(settings: showSettings)
    }

    private var alert: [NSMenuItem] {
        monitor.isAlerting ? [ActionItem("Stop alert", symbol: "bell.slash", run: monitor.answer)] : []
    }

    private var next: [NSMenuItem] {
        if let problem = monitor.problem {
            let fix = problem.button.map { button in ActionItem("\(button)…") { problem.fix(showWelcome: showWelcome) } }
            return [.sectionHeader(title: problem.title), fix].compactMap { $0 }
        }
        guard let meeting = monitor.plan.meeting else { return [ActionItem("\(monitor.emptyTitle) today or tomorrow", run: openCard)] }
        let title = meeting.title.shortened(to: Self.longestTitle)
        let item = switch meeting.link {
        case let link? where link.service != nil: self.item("Join \(title)", symbol: "video", for: meeting)
        case .some: self.item("Open link for \(title)", symbol: "arrow.up.right.square", for: meeting)
        case nil: self.item(title, symbol: "calendar", for: meeting)
        }
        if #available(macOS 14.4, *) {
            let countdown = Countdown(start: meeting.start, now: monitor.now).spoken
            item.subtitle = countdown.prefix(1).capitalized + countdown.dropFirst()
        }
        return [item]
    }

    private var actions: [NSMenuItem] {
        let countdown = ActionItem("Show floating countdown", run: toggleCountdown)
        countdown.state = isCountdownShown ? .on : .off
        let isPreview = monitor.plan.alert == .preview
        return [
            countdown,
            ActionItem(isPreview ? "Stop preview" : "Preview alert", run: isPreview ? monitor.answer : monitor.startPreview),
            ActionItem("Refresh", key: "r") { monitor.reload(syncs: true) },
        ]
    }

    /// One line of the day, with the times and the titles below each other.
    private func row(for meeting: Meeting, timeWidth: CGFloat) -> NSMenuItem {
        let title = meeting.title.shortened(to: Self.longestTitle)
        let item = item("\(meeting.startTime) \(title)", for: meeting)
        let columns = NSMutableParagraphStyle()
        columns.tabStops = [NSTextTab(textAlignment: .right, location: timeWidth), NSTextTab(textAlignment: .left, location: timeWidth + 10)]
        item.attributedTitle = NSAttributedString(string: "\t\(meeting.startTime)\t\(title)", attributes: [.font: Self.font, .paragraphStyle: columns])
        return item
    }

    /// Opens the link. A meeting without one leads to the card.
    private func item(_ title: String, symbol: String? = nil, for meeting: Meeting) -> NSMenuItem {
        guard let link = meeting.link else { return ActionItem(title, symbol: symbol, run: openCard) }
        let item = ActionItem(title, symbol: symbol) { monitor.join(meeting) }
        item.badge = NSMenuItemBadge(string: link.place)
        return item
    }
}
