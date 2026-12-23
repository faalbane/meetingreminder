import AppKit
import Testing
@testable import MeetingReminder

@MainActor
struct MeetingMonitorTests {
    let standup = CalendarEvent.test("Standup", at(10), link: "https://zoom.us/j/1")

    @Test func ringsWithTheChosenSoundUntilTheAnswer() async {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9))
        mac.preferences.sound = "Hero"
        await mac.monitor.load()
        #expect(mac.bell.rung.isEmpty && mac.monitor.nextUpdate == at(9, 55))

        await mac.wake(at: at(9, 55))
        #expect(mac.bell.rung == ["Hero"] && mac.monitor.rings == 1 && mac.monitor.isAlerting)

        mac.monitor.answer()
        #expect(!mac.bell.isPlaying && !mac.monitor.isAlerting && mac.monitor.nextUpdate == at(10))
    }

    @Test func joiningOpensTheCallAndEndsTheAlerts() async throws {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9, 55))
        await mac.monitor.load()
        let meeting = try #require(mac.monitor.plan.meeting)

        mac.monitor.join(meeting)
        #expect(mac.opened == [meeting] && !mac.bell.isPlaying && !mac.monitor.isAlerting)
        await mac.wake(at: at(10))
        #expect(mac.bell.rung.count == 1, "no second bell for someone who is in the call")
    }

    @Test func openingTheLinkInTheMorningKeepsTheAlert() async throws {
        let mac = FakeMac(FakeCalendar([standup]), at: at(8))
        await mac.monitor.load()
        mac.monitor.join(try #require(mac.monitor.meetings.first))
        #expect(mac.opened.count == 1)
        await mac.wake(at: at(9, 55))
        #expect(mac.bell.rung.count == 1 && mac.monitor.isAlerting)
    }

    @Test func lightsUpWithoutASoundDuringAnotherMeeting() async {
        let mac = FakeMac(FakeCalendar([.test("Workshop", at(9), minutes: 120, people: true), standup]), at: at(9, 55))
        await mac.monitor.load()
        #expect(mac.monitor.rings == 1 && mac.bell.rung.isEmpty)
    }

    @Test func asksAboutTheMicrophoneOnlyWhenAJoinedCallMayRunOver() async throws {
        let calendar = FakeCalendar([.test("Client", at(9), minutes: 50, link: "https://zoom.us/j/2"), standup])
        let mac = FakeMac(calendar, at: at(8, 50))
        mac.microphone.isRunning = true
        await mac.monitor.load()
        mac.monitor.join(try #require(mac.monitor.meetings.first))
        #expect(mac.microphone.questions == 0)
        calendar.events = [standup]
        await mac.wake(at: at(9, 55))
        #expect(mac.microphone.questions == 1 && mac.monitor.rings == 1 && mac.bell.rung.isEmpty)
    }

    @Test func remembersJoiningACallThatBeganDaysAgo() async throws {
        let conference = CalendarEvent.test("Conference", at(9, day: 12), minutes: 4 * 1440, link: "https://zoom.us/j/2")
        let mac = FakeMac(FakeCalendar([conference, standup]), at: at(9, 50))
        await mac.monitor.load()
        mac.monitor.join(try #require(mac.monitor.meetings.first))
        await mac.wake(at: at(9, 55))
        #expect(mac.monitor.rings == 1 && mac.bell.rung.isEmpty)
    }

    @Test func aHiddenTitleOnlyReachesTheAppForNotes() async throws {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9, 55))
        mac.preferences.showsTitles = false
        await mac.monitor.load()
        let meeting = try #require(mac.monitor.plan.meeting)
        #expect(mac.monitor.meetings == [meeting] && meeting.title == "Meeting")
        #expect(meeting.start == at(10) && meeting.link?.service == "Zoom" && meeting.calendar == .work)
        mac.monitor.join(meeting)
        #expect(mac.opened.map(\.fullTitle) == ["Standup"])
    }

    @Test func noneMeansNoSound() async {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9, 55))
        mac.preferences.sound = nil
        await mac.monitor.load()
        #expect(mac.monitor.rings == 1 && mac.bell.rung.isEmpty)
    }

    @Test func aPreviewWorksWithoutMeetingsAndStops() async {
        let mac = FakeMac(FakeCalendar(), at: at(9))
        await mac.monitor.load()
        mac.monitor.startPreview()
        #expect(mac.monitor.plan.alert == .preview && mac.bell.isPlaying)
        mac.monitor.answer()
        #expect(mac.monitor.plan.alert == nil && !mac.bell.isPlaying)
    }

    @Test func waitsWithTheBellWhileTheScreenIsLocked() async {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9, 55))
        mac.isLocked = true
        await mac.monitor.load()
        #expect(mac.bell.rung.isEmpty)
        mac.isLocked = false
        await mac.wake(at: at(9, 57))
        #expect(mac.bell.rung.count == 1)
    }

    /// macOS says that the screen is unlocked while it still counts as locked.
    @Test func ringsWhenTheNewsOfUnlockingComesTooEarly() async throws {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9, 55))
        mac.isLocked = true
        mac.monitor.start()
        try await eventually { mac.monitor.isAlerting }
        let looks = mac.looks
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        try await eventually { mac.looks > looks }
        #expect(mac.bell.rung.isEmpty)
        mac.isLocked = false
        try await eventually { mac.bell.rung.count == 1 }
    }

    @Test func wakesUpOnlyAsOftenAsSomebodyCanSee() async {
        let mac = FakeMac(FakeCalendar([standup]), at: at(9, 30, 10))
        await mac.monitor.load()
        #expect(mac.monitor.nextUpdate == at(9, 55), "nothing shows the time")
        mac.monitor.visibleCountdowns = [.menuBar]
        #expect(mac.monitor.nextUpdate == at(9, 31))
        mac.monitor.visibleCountdowns = [.menuBar, .pill]
        #expect(mac.monitor.nextUpdate == at(9, 30, 11))
        mac.isLocked = true
        await mac.monitor.load()
        #expect(mac.monitor.nextUpdate != at(9, 30, 11), "nobody is there")
    }

    @Test func sleepsWithoutMeetings() async {
        let mac = FakeMac(FakeCalendar(), at: at(9))
        mac.monitor.visibleCountdowns = [.menuBar, .pill]
        await mac.monitor.load()
        #expect(mac.monitor.nextUpdate == nil)
    }

    @Test(arguments: [(CalendarAccess.granted, CalendarProblem?.none), (.addOnly, .addOnly), (.refused, .refused)])
    func noticesTheAnswerAboutAccess(answer: CalendarAccess, problem: CalendarProblem?) async {
        let calendar = FakeCalendar([standup], access: .notAsked)
        calendar.answer = answer
        let mac = FakeMac(calendar, at: at(9))
        #expect(mac.monitor.problem == .notAsked)
        await mac.monitor.askForAccess()
        #expect(mac.monitor.problem == problem && mac.monitor.meetings.isEmpty == (problem != nil))
    }

    @Test func stopsAtOnceWhenAccessIsTakenAway() async {
        let calendar = FakeCalendar([standup])
        let mac = FakeMac(calendar, at: at(9, 55))
        await mac.monitor.load()
        calendar.access = .refused
        await mac.monitor.load()
        #expect(mac.monitor.problem == .refused && mac.monitor.plan == AlertPlan())
    }

    @Test func mentionsAccountsOnlyWhenNothingIsThere() async {
        let calendar = FakeCalendar()
        calendar.hasAccount = false
        let mac = FakeMac(calendar, at: at(9))
        await mac.monitor.load()
        #expect(mac.monitor.problem == .noAccount)
        calendar.events = [standup]
        await mac.monitor.load()
        #expect(mac.monitor.problem == nil, "somebody keeps meetings on this Mac only, and that is fine")
    }

    @Test func followsSettingsAndCalendarWhileItRuns() async throws {
        let calendar = FakeCalendar([standup, .test("Dentist", at(12), on: .home)])
        let mac = FakeMac(calendar, at: at(9))
        mac.monitor.start()
        try await eventually { mac.monitor.meetings.count == 2 }
        mac.preferences.hiddenCalendars = ["home"]
        try await eventually { mac.monitor.meetings.map(\.title) == ["Standup"] }
        mac.preferences.leadMinutes = 10
        try await eventually { mac.monitor.nextUpdate == at(9, 50) }
        mac.preferences.showsTitles = false
        try await eventually { mac.monitor.meetings.map(\.title) == ["Meeting"] }
        calendar.events = []
        mac.monitor.reload()
        try await eventually { mac.monitor.meetings.isEmpty }
    }

    /// Waits for work that other parts have to do first.
    private func eventually(_ condition: () -> Bool) async throws {
        for _ in 0..<1000 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(condition())
    }
}

@MainActor
struct WakeTimerTests {
    @Test func callsOnceAndCanBeCalledOff() async throws {
        let timer = WakeTimer()
        var calls: [String] = []
        timer.schedule(after: 0.01, leeway: 0) { calls.append("first") }
        timer.schedule(after: 0.02, leeway: 0) { calls.append("second") }
        try await Task.sleep(for: .milliseconds(150))
        #expect(calls == ["second"])
        timer.schedule(after: 0.01, leeway: 0.01) { calls.append("third") }
        timer.cancel()
        try await Task.sleep(for: .milliseconds(100))
        #expect(calls == ["second"])
    }
}
