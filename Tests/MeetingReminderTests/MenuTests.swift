import AppKit
import Testing
@testable import MeetingReminder

@MainActor
struct MenuTests {
    private let events: [CalendarEvent] = [
        .test("Standup", at(10), link: "https://zoom.us/j/1"),
        .test("Lunch", at(12)),
        .test("Board", at(14), link: "https://rooms.example.com/board"),
        .test("Planning", at(9, day: 15), link: "https://meet.google.com/abc-defg-hij"),
    ]

    private func mac(_ events: [CalendarEvent], access: CalendarAccess = .granted, at time: Date = at(9, 30)) async -> FakeMac {
        let mac = FakeMac(FakeCalendar(events, access: access), at: time)
        await mac.monitor.load()
        return mac
    }

    private func choose(_ item: NSMenuItem) {
        _ = item.target?.perform(item.action, with: item)
    }

    @Test func listsEveryMeetingAndWhereItsLinkGoes() async {
        let items = await mac(events).menu()
        #expect(items.first?.title == "Join Standup" && items.first?.badge?.stringValue == "Zoom")
        let headers = items.filter(\.isSectionHeader).map(\.title)
        let rows = items.filter { $0.attributedTitle != nil }
        #expect(headers.count == 2 && rows.count == 4)
        #expect(zip(rows, ["Standup", "Lunch", "Board", "Planning"]).allSatisfy { $0.title.hasSuffix($1) })
        #expect(rows.map { $0.badge?.stringValue } == ["Zoom", nil, "rooms.example.com", "Google Meet"])
    }

    @Test func hidesTitlesAndNothingElse() async {
        let titles = ["Standup", "Lunch", "Board", "Planning"]
        let mac = await mac(events)
        let before = mac.menu().filter { $0.attributedTitle != nil }
        mac.preferences.showsTitles = false
        await mac.monitor.load()

        let items = mac.menu()
        let rows = items.filter { $0.attributedTitle != nil }
        #expect(items.first?.title == "Join Meeting" && rows.allSatisfy { $0.title.hasSuffix("\tMeeting") })
        #expect(rows.map { $0.title.dropLast("Meeting".count) } == zip(before, titles).map { $0.title.dropLast($1.count) }, "the times stay")
        #expect(rows.map { $0.badge?.stringValue } == before.map { $0.badge?.stringValue })
        let texts = items.flatMap { [$0.title, $0.attributedTitle?.string, $0.toolTip, $0.accessibilityLabel()] }.compactMap { $0 }
        #expect(!texts.contains { text in titles.contains(where: text.contains) })
    }

    @Test func joinsFromTheMenuAndLeadsToTheCardWithoutALink() async throws {
        let mac = await mac(events)
        var cards = 0
        let items = mac.menu(openCard: { cards += 1 })
        choose(try #require(items.first { $0.title.hasSuffix("Planning") }))
        #expect(mac.opened.map(\.title) == ["Planning"] && cards == 0)
        choose(try #require(items.first { $0.title.hasSuffix("Lunch") }))
        #expect(mac.opened.count == 1 && cards == 1)
    }

    @Test func neverCallsAnUnknownLinkACall() async {
        let items = await mac([events[2]]).menu()
        #expect(items.first?.title == "Open link for Board" && items.first?.badge?.stringValue == "rooms.example.com")
    }

    @Test func stopsAnAlertFromTheTop() async throws {
        let mac = await mac(events, at: at(9, 55))
        let first = try #require(mac.menu().first)
        #expect(first.title == "Stop alert")
        choose(first)
        #expect(!mac.monitor.isAlerting && mac.menu().first?.title == "Join Standup")
    }

    @Test func theSameItemStartsAndStopsAPreview() async throws {
        let mac = await mac([])
        choose(try #require(mac.menu().first { $0.title == "Preview alert" }))
        #expect(mac.monitor.plan.alert == .preview)
        choose(try #require(mac.menu().first { $0.title == "Stop preview" }))
        #expect(mac.monitor.plan.alert == nil)
    }

    @Test func saysWhyItIsEmpty() async {
        #expect(await mac([]).menu().first?.title == "No meetings today or tomorrow")
        let conference = CalendarEvent.test("Conference", at(9, day: 13), minutes: 3 * 1440)
        #expect(await mac([conference]).menu().first?.title == "No other meetings today or tomorrow")
        #expect(await mac(events, access: .refused).menu().prefix(2).map(\.title) == ["Calendar access is off", "Open System Settings…"])
        #expect(await mac(events, access: .restricted).menu().prefix(2).map(\.title) == ["Calendar access is blocked", ""])
    }

    @Test func showsWhetherTheCountdownFloats() async {
        let mac = await mac(events)
        #expect([true, false].map { shown in mac.menu(isCountdownShown: shown).first { $0.title == "Show floating countdown" }?.state } == [.on, .off])
    }

    @Test func staysNarrowWithALongTitle() async {
        let items = await mac([.test(String(repeating: "Very long ", count: 40), at(10))]).menu()
        #expect(items.allSatisfy { $0.title.count < 70 })
    }
}

@MainActor
struct MenuBarLabelTests {
    private func label(_ style: Preferences.MenuBarStyle, titles: Bool = true, title: String = "Standup", isPreview: Bool = false) -> MenuBarLabel {
        var meeting = Meeting.test(title, at(10))
        meeting.isTitleHidden = !titles
        var history = AlertHistory()
        history.answer(.meeting(meeting.id, at: at(9, 55)))
        if isPreview { history.startPreview(at: at(9, 56)) }
        let plan = AlertPlan(for: [meeting], rules: AlertRules(), history: history, isLocked: false, isMicrophoneInUse: false, now: at(9, 56))
        return MenuBarLabel(plan: plan, now: at(9, 56), style: style)
    }

    @Test func followsTheChosenStyle() {
        #expect(label(.icon).text == "")
        #expect(label(.countdown).text == "4m")
        #expect(label(.countdownAndTitle).text == "4m Standup")
        #expect(label(.countdownAndTitle, title: "Quarterly planning with everybody").text == "4m Quarterly planning with…")
    }

    @Test func hidesTitlesEverywhere() {
        for style in Preferences.MenuBarStyle.allCases {
            let label = label(style, titles: false)
            #expect(!label.text.contains("Standup") && !label.description.contains("Standup"))
        }
        #expect(label(.countdownAndTitle, titles: false).text == "4m")
        #expect(label(.countdown, titles: false).description == "Meeting, starts in 4 minutes")
    }

    @Test func onlyCountsInWordsWhereTheCountdownIsKeptUpToDate() {
        #expect(label(.countdown).description == "Standup, starts in 4 minutes")
        #expect(label(.icon).description.hasPrefix("Standup, starts at"))
    }

    @Test func becomesABell() {
        #expect(label(.icon).symbol == "calendar")
        #expect(label(.icon, isPreview: true).symbol == "bell.fill")
    }

    @Test func isOnlyAnIconWithoutMeetings() {
        #expect(MenuBarLabel(plan: AlertPlan(), now: at(9), style: .countdownAndTitle).text == "")
    }
}
