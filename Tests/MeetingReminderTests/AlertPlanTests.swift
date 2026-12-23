import Foundation
import Testing
@testable import MeetingReminder

@Suite struct AlertPlanTests {
    let standup = Meeting.test("Standup", at(10))

    /// Three rings, three seconds apart.
    private func rings(_ title: String, _ start: Date, isQuiet: Bool = false) -> [Simulation.Ring] {
        [0, 3, 6].map { Simulation.Ring(title: title, time: start + $0, isQuiet: isQuiet) }
    }

    // MARK: Ringing

    @Test func ringsThreeTimesAheadAndThreeTimesAtTheStart() {
        var day = Simulation([standup], from: at(8))
        day.run(until: at(11))
        #expect(day.rings == rings("Standup", at(9, 55)) + rings("Standup", at(10)))
    }

    @Test(arguments: [1, 2, 5, 10, 15])
    func ringsAtTheChosenLeadTime(minutes: Int) {
        var day = Simulation([standup], from: at(8))
        day.rules.leadMinutes = minutes
        day.rules.ringsAtStart = false
        day.run(until: at(11))
        #expect(day.rings == rings("Standup", at(10) - Double(minutes) * 60))
    }

    @Test func repeatsOnlyWhenAskedAndOnlyUntilAnswered() {
        var day = Simulation([standup], from: at(8))
        day.rules.repeatsUntilAnswered = true
        day.run(until: at(9, 57))
        #expect(day.rings.count == 41)
        day.ok()
        day.run(until: at(9, 59, 59))
        #expect(day.rings.count == 41)
        day.run(until: at(12))
        #expect(day.rings.count == 41 + 200, "from the start until ten minutes later, and no longer")
    }

    @Test func okAnswersThisAlertButNotTheOneAtTheStart() {
        var day = Simulation([standup], from: at(9, 55))
        #expect(day.plan.alert == .meeting(standup.id, at: at(9, 55)))
        day.ok()
        #expect(day.plan.alert == nil && day.plan.meeting == standup)
        day.run(until: at(10))
        #expect(day.plan.alert == .meeting(standup.id, at: at(10)))
        day.ok()
        day.run(until: at(11))
        #expect(day.rings.map(\.time) == [at(9, 55), at(10)])
    }

    @Test func theAlertWaitsForAnAnswerAfterTheLastRing() {
        var day = Simulation([standup], from: at(9, 55))
        day.run(until: at(9, 59))
        #expect(day.plan.alert == .meeting(standup.id, at: at(9, 55)) && !day.plan.ringsNow)
        day.run(until: at(10, 9, 59))
        #expect(day.plan.alert == .meeting(standup.id, at: at(10)))
        day.run(until: at(10, 10))
        #expect(day.plan.alert == nil)
    }

    // MARK: Two meetings

    @Test func twoMeetingsAtTheSameTimeEachAlert() {
        let client = Meeting.test("Client", at(10))
        var day = Simulation([client, standup], from: at(9, 55))
        #expect(day.plan.meeting == client)
        day.ok()
        #expect(day.plan.alert == .meeting(standup.id, at: at(9, 55)) && day.plan.meeting == standup)
        day.ok()
        #expect(day.plan.alert == nil)
        #expect(Set(day.rings.map(\.title)) == ["Client"], "the second waits three seconds, or both would sound as one")
    }

    @Test func twoMeetingsAtTheSameTimeBothRingWhenNobodyAnswers() {
        let client = Meeting.test("Client", at(10))
        var day = Simulation([client, standup], from: at(9, 55))
        day.run(until: at(9, 59))
        #expect(day.rings == rings("Client", at(9, 55)) + rings("Standup", at(9, 55, 9)))
        #expect(day.plan.alert == .meeting(standup.id, at: at(9, 55)), "stays on the one that rang last")
        day.ok()
        #expect(day.plan.alert == .meeting(client.id, at: at(9, 55)), "and the other still waits for an answer")
    }

    @Test func repeatingAlertsTakeTurns() {
        let client = Meeting.test("Client", at(10))
        var day = Simulation([client, standup], from: at(8))
        day.rules.repeatsUntilAnswered = true
        day.run(until: at(9, 55, 35))
        let turn = ["Client", "Client", "Client", "Standup", "Standup", "Standup"]
        #expect(day.rings.map(\.title) == turn + turn)
    }

    @Test func aNewAlertDoesNotWaitForAnOlderOne() {
        let next = Meeting.test("Client", at(10, 3))
        var day = Simulation([standup, next], from: at(9))
        day.run(until: at(9, 59))
        #expect(day.rings == rings("Standup", at(9, 55)) + rings("Client", at(9, 58)))
        #expect(day.plan.meeting == next)
    }

    // MARK: Preview

    @Test func aPreviewNeverAnswersARealMeeting() {
        let afternoon = Meeting.test("Client", at(15))
        var day = Simulation([afternoon], from: at(14))
        day.preview()
        #expect(day.plan.alert == .preview && day.plan.meeting == afternoon && day.plan.ringsNow)
        day.ok()
        #expect(day.plan.alert == nil)
        day.run(until: at(16))
        #expect(day.rings.map(\.title) == ["Preview"] + Array(repeating: "Client", count: 6))
        #expect(day.rings[1].time == at(14, 55))
    }

    @Test func joiningDuringAPreviewDoesNotSilenceTheRealAlert() {
        let afternoon = Meeting.test("Client", at(15))
        var day = Simulation([afternoon], from: at(14))
        day.preview()
        day.join(afternoon)
        #expect(day.plan.alert == nil)
        day.run(until: at(14, 56))
        #expect(day.rings.filter { $0.title == "Client" }.count == 3)
    }

    @Test func aPreviewWorksWithoutMeetingsAndEndsByItself() {
        var day = Simulation([], from: at(14))
        day.preview()
        #expect(day.plan.alert == .preview && day.plan.meeting == nil)
        day.run(until: at(14, 0, 29))
        #expect(day.rings == rings("Preview", at(14)) && day.plan.alert == .preview)
        day.run(until: at(14, 0, 30))
        #expect(day.plan.alert == nil)
        day.preview()
        day.run(until: at(14, 0, 59))
        #expect(day.rings.count == 6, "a second preview rings again")
    }

    @Test func aRealAlertTakesOverFromAPreview() {
        var day = Simulation([standup], from: at(9, 54, 50))
        day.preview()
        day.run(until: at(9, 55, 2))
        #expect(day.plan.alert == .meeting(standup.id, at: at(9, 55)))
        day.ok()
        #expect(day.plan.alert == nil, "the preview does not come back")
    }

    // MARK: Joining

    @Test(arguments: [at(9, 45), at(9, 50), at(9, 59), at(10, 1)], [1, 5, 15])
    func joiningStopsTheAlertsOfThatMeeting(time: Date, leadMinutes: Int) {
        var day = Simulation([standup], from: time)
        day.rules.leadMinutes = leadMinutes
        day.join(standup)
        let before = day.rings.count
        day.run(until: at(11))
        #expect(day.plan.alert == nil && day.rings.count == before)
    }

    @Test func joiningOneMeetingLeavesTheOtherAlone() {
        let client = Meeting.test("Client", at(10))
        var day = Simulation([client, standup], from: at(9, 55))
        day.join(client)
        #expect(day.plan.alert == .meeting(standup.id, at: at(9, 55)))
    }

    @Test(arguments: [at(8), at(9, 44, 59)])
    func openingTheLinkEarlyDoesNotSilenceTheLaterAlert(time: Date) {
        var day = Simulation([standup], from: time)
        day.join(standup)
        day.run(until: at(11))
        #expect(day.rings == rings("Standup", at(9, 55)) + rings("Standup", at(10)))
    }

    @Test func openingALinkThatIsNoCallIsOnlyAnOK() {
        let board = Meeting.test("Board", at(10), link: "https://rooms.example.com/board")
        var day = Simulation([board], from: at(9, 55))
        day.join(board)
        #expect(day.plan.alert == nil && !day.history.hasJoined(board.id))
        day.run(until: at(10))
        #expect(day.plan.alert == .meeting(board.id, at: at(10)))
        day.join(board)
        day.run(until: at(11))
        #expect(day.rings.map(\.time) == [at(9, 55), at(10)])
    }

    // MARK: Another lead time

    @Test(arguments: [true, false])
    func aShorterLeadTimeChosenAfterTheAlertGetsOneOfItsOwn(isAnswered: Bool) {
        var day = Simulation([standup], from: at(8))
        day.rules.leadMinutes = 15
        day.run(until: at(9, 50))
        if isAnswered { day.ok() }
        day.rules.leadMinutes = 5
        #expect(day.plan.alert == nil)
        day.run(until: at(9, 59))
        #expect(day.rings == rings("Standup", at(9, 45)) + rings("Standup", at(9, 55)))
    }

    @Test func aLongerLeadTimeDoesNotRingAgainAfterTheAnswer() {
        var day = Simulation([standup], from: at(9, 55))
        day.ok()
        day.rules.leadMinutes = 15
        day.run(until: at(9, 59))
        #expect(day.rings.count == 1 && day.plan.alert == nil)
    }

    // MARK: Being late

    @Test(arguments: [true, false])
    func wakingUpAfterTheStartStillAlerts(ringsAtStart: Bool) {
        var evening = Simulation([standup], from: at(9))
        evening.rules.ringsAtStart = ringsAtStart
        for time in [at(10, 2), at(10, 9, 59)] {
            let day = evening.wakingUp(at: time)
            #expect(day.plan.meeting == standup && day.rings.map(\.time) == [time])
        }
        #expect(evening.wakingUp(at: at(10, 10)).rings.isEmpty, "ten minutes late is too late")
    }

    @Test func aStartedMeetingStaysUntilTheNextOneIsDue() {
        let long = Meeting.test("Workshop", at(10), minutes: 300)
        let next = Meeting.test("Client", at(14))
        var day = Simulation([long, next], from: at(9, 55))
        for time in [at(10, 6), at(12), at(13, 54, 59)] {
            day.run(until: time)
            #expect(day.plan.meeting == long)
        }
        day.run(until: at(13, 55))
        #expect(day.plan.meeting == next)
        day.join(next)
        day.run(until: at(14, 1))
        #expect(day.plan.meeting == next, "the workshop has had its time")
    }

    @Test func aJoinedMeetingMakesWayOnceItHasStarted() {
        let next = Meeting.test("Client", at(14))
        var day = Simulation([standup, next], from: at(9, 56))
        day.join(standup)
        #expect(day.plan.meeting == standup)
        day.run(until: at(10))
        #expect(day.plan.meeting == next)
    }

    @Test func aJoinedMeetingStaysWhenNothingElseIsComing() {
        var day = Simulation([standup], from: at(9, 56))
        day.join(standup)
        day.run(until: at(10, 20))
        #expect(day.plan.meeting == standup, "so that a dropped call is one click away")
        day.run(until: at(10, 30))
        #expect(day.plan.meeting == nil)
    }

    @Test func anEntryWithNothingToJoinDoesNotHideTheNextMeeting() {
        let focus = Meeting.test("Focus time", at(10), minutes: 180, link: nil)
        let next = Meeting.test("Client", at(12))
        var day = Simulation([focus, next], from: at(9, 55))
        day.run(until: at(10, 9))
        #expect(day.plan.meeting == focus)
        var answered = day
        answered.ok()
        #expect(answered.plan.meeting == next)
        day.run(until: at(10, 10))
        #expect(day.plan.meeting == next)
    }

    @Test func aMovedMeetingAlertsAgain() {
        var day = Simulation([standup], from: at(9, 55))
        day.join(standup)
        day.meetings = [.test("Standup", at(10, 30))]
        #expect(day.plan.alert == nil)
        day.run(until: at(10, 25))
        #expect(day.rings.map(\.time) == [at(9, 55), at(10, 25)] && !day.rings.contains { $0.isQuiet })
    }

    @Test func aConferenceLeavesThePillToTheMeetingsInIt() {
        let conference = Meeting.test("Conference", at(9, day: 13), minutes: 3 * 1440)
        var days = Simulation([conference], from: at(8, 55, day: 13))
        #expect(days.plan.meeting == conference)
        days.run(until: at(9, 10, day: 13))
        #expect(days.plan.meeting == nil && days.plan.alert == nil)
        days.meetings = [conference, standup]
        #expect(days.plan.meeting == standup)
        days.run(until: at(10, 20))
        #expect(days.plan.meeting == standup, "and not a conference that began 25 hours ago")
    }

    @Test func aMeetingThatIsCancelledStopsRinging() {
        var day = Simulation([standup], from: at(9, 55))
        day.meetings = []
        #expect(day.plan == AlertPlan())
    }

    // MARK: Staying quiet

    @Test func isQuietInAnotherMeeting() {
        let workshop = Meeting.test("Workshop", at(9), minutes: 58, link: nil, people: true)
        var day = Simulation([workshop, standup], from: at(9, 11))
        day.run(until: at(11))
        #expect(day.rings == rings("Standup", at(9, 55), isQuiet: true) + rings("Standup", at(10)), "the workshop is over at 9:58")
    }

    @Test func isNotQuietWhenSwitchedOffOrDuringFocusTime() {
        let workshop = Meeting.test("Workshop", at(9), minutes: 120, link: nil, people: true)
        var day = Simulation([workshop, standup], from: at(9, 11))
        day.rules.isQuietInMeetings = false
        day.run(until: at(11))
        #expect(day.rings.count == 6 && !day.rings.contains { $0.isQuiet })

        let focus = Meeting.test("Focus time", at(9), minutes: 120, link: nil)
        day = Simulation([focus, standup], from: at(9, 11))
        day.run(until: at(11))
        #expect(day.rings.count == 6 && !day.rings.contains { $0.isQuiet })
    }

    @Test func meetingsAtTheSameTimeDoNotSilenceEachOther() {
        let client = Meeting.test("Client", at(10))
        var day = Simulation([client, standup], from: at(10))
        day.join(client)
        day.run(until: at(10, 1))
        #expect(day.rings == [.init(title: "Client", time: at(10))] + rings("Standup", at(10, 0, 3), isQuiet: true), "in the client call now")
    }

    @Test func aJoinedCallCountsFromTheClick() {
        let client = Meeting.test("Client", at(10))
        var day = Simulation([client, standup], from: at(9, 50))
        day.join(client)
        day.run(until: at(9, 59))
        #expect(day.rings == rings("Standup", at(9, 55), isQuiet: true))
    }

    /// The call is planned until 9:50.
    @Test(arguments: [(at(9, 55), true, true), (at(9, 55), false, false), (at(11, 49), true, true), (at(11, 50), true, false)])
    func aJoinedCallThatRunsOverCountsWhileTheMicrophoneIsInUse(time: Date, isMicrophoneInUse: Bool, isQuiet: Bool) {
        let call = Meeting.test("Client", at(9), minutes: 50)
        var day = Simulation([call], from: at(8, 50))
        day.join(call)
        // Meetings that are over are not on the list any more.
        day.meetings = [.test("Standup", time + 5 * 60)]
        day.isMicrophoneInUse = isMicrophoneInUse
        day.run(until: time + 60)
        #expect(day.rings == rings("Standup", time, isQuiet: isQuiet))
    }

    @Test func aMicrophoneThatIsAlwaysOnSilencesNothing() {
        let call = Meeting.test("Client", at(9), minutes: 50)
        var day = Simulation([call, standup], from: at(9, 11))
        day.isMicrophoneInUse = true
        day.run(until: at(11))
        #expect(day.rings == rings("Standup", at(9, 55)) + rings("Standup", at(10)), "nobody clicked Join")
    }

    @Test(arguments: [(240, true), (241, false)])
    func aDayInTheOfficeIsNotAMeeting(minutes: Double, isQuiet: Bool) {
        let office = Meeting.test("Team in the office", at(9), minutes: minutes, link: nil, people: true)
        var day = Simulation([office, standup], from: at(9, 11))
        day.run(until: at(9, 59))
        #expect(day.rings == rings("Standup", at(9, 55), isQuiet: isQuiet))
    }

    @Test func aWeekOnCallSilencesNothing() {
        let week = Meeting.test("On call", at(9, day: 13), minutes: 7 * 1440, link: nil, people: true)
        var day = Simulation([week, .test("Client", at(11))], from: at(9))
        day.run(until: at(12))
        #expect(day.rings == rings("Client", at(10, 55)) + rings("Client", at(11)))
    }

    @Test func aLongCallCountsOnTheDayItIsJoined() {
        let conference = Meeting.test("Conference", at(9, day: 13), minutes: 3 * 1440)
        let sameDay = Meeting.test("Client", at(15, day: 13))
        var days = Simulation([conference, sameDay, standup], from: at(8, 50, day: 13))
        days.join(conference)
        days.run(until: at(9, 59))
        let quiet = rings("Client", at(14, 55, day: 13), isQuiet: true) + rings("Client", at(15, day: 13), isQuiet: true)
        #expect(days.rings == quiet + rings("Standup", at(9, 55)))
    }

    @Test func ringsWaitWhileTheScreenIsLocked() {
        var day = Simulation([standup], from: at(9, 50))
        day.isLocked = true
        day.run(until: at(9, 57))
        #expect(day.rings.isEmpty && day.plan.alert == .meeting(standup.id, at: at(9, 55)))
        day.isLocked = false
        day.run(until: at(9, 58))
        #expect(day.rings == rings("Standup", at(9, 57)))
    }

    // MARK: The clock

    @Test func theNightTheClocksGoForward() {
        // At 2:00 on 8 March the clock jumps to 3:00.
        let early = Meeting.test("Early", at(3, 2, day: 8, month: 3))
        var night = Simulation([early], from: at(1, 50, day: 8, month: 3))
        night.run(until: at(4, day: 8, month: 3))
        #expect(night.rings == rings("Early", at(1, 57, day: 8, month: 3)) + rings("Early", at(3, 2, day: 8, month: 3)))
    }

    @Test func theNightTheClocksGoBack() {
        // On 1 November 1:30 comes twice. This is the second one.
        let first = at(1, 30, day: 1, month: 11)
        let second = Meeting.test("Late", first + 3600)
        var night = Simulation([second], from: at(0, day: 1, month: 11))
        night.run(until: first + 10)
        #expect(night.rings.isEmpty)
        night.run(until: second.end)
        #expect(night.rings.first?.time == first + 3600 - 300)
    }

    @Test func settingTheClockBackDoesNotStopTheBell() {
        var history = AlertHistory()
        history.ring(.meeting(standup.id, at: at(9, 55)), at: at(10, 55))
        #expect(AlertPlan(for: [standup], rules: AlertRules(), history: history, isLocked: false, isMicrophoneInUse: false, now: at(9, 55)).ringsNow)
    }

    /// The app sleeps until `nextChange`, so a change before it would be a missed meeting.
    @Test(arguments: 0..<12)
    func nothingChangesBeforeThePlanSaysSo(seed: UInt64) {
        var random = SeededGenerator(state: seed)
        let meetings = (0..<4).map { number in
            Meeting.test("\(number)", at(9) + Double(Int.random(in: 0..<60, using: &random)) * 60, minutes: Double(Int.random(in: 0..<50, using: &random)),
                         link: Bool.random(using: &random) ? "https://zoom.us/j/1" : nil, people: Bool.random(using: &random))
        }.sorted { $0.start < $1.start }
        let rules = AlertRules(leadMinutes: [1, 2, 5, 10, 15].randomElement(using: &random)!, ringsAtStart: .random(using: &random))
        var history = AlertHistory()
        var plan = AlertPlan()
        var surprises: [Date] = []
        for now in stride(from: at(8, 45), to: at(10, 45), by: 1) {
            var fresh = AlertPlan(for: meetings, rules: rules, history: history, isLocked: false, isMicrophoneInUse: false, now: now)
            let isSame = fresh.meeting == plan.meeting && fresh.alert == plan.alert && !fresh.ringsNow
            if !isSame, plan.nextChange.map({ now < $0 }) == true { surprises.append(now) }
            if fresh.ringsNow, let alert = fresh.alert {
                history.ring(alert, at: now)
                switch Int.random(in: 0..<8, using: &random) {
                case 0: history.answer(alert)
                case 1: fresh.meeting.map { history.join($0, at: now) }
                default: break
                }
                fresh = AlertPlan(for: meetings, rules: rules, history: history, isLocked: false, isMicrophoneInUse: false, now: now)
            }
            plan = fresh
        }
        #expect(surprises.isEmpty)
    }

    @Test func forgetsMeetingsThatAreLongOver() {
        let client = Meeting.test("Client", at(10))
        let alert = MeetingAlert.meeting(standup.id, at: at(10))
        var history = AlertHistory()
        history.join(client, at: at(10))
        history.ring(alert, at: at(10))
        history.answer(alert)
        history.forget(before: at(9))
        #expect(history.hasJoined(client.id) && history.isAnswered(alert) && history.rings(of: alert) == 1)
        history.forget(before: at(12))
        #expect(!history.hasJoined(client.id) && !history.isAnswered(alert) && history.rings(of: alert) == 0)
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 29)
    }
}
