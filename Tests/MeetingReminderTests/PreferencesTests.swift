import Foundation
import Testing
@testable import MeetingReminder

@MainActor
struct PreferencesTests {
    @Test func startsWithTheUsualChoices() {
        let preferences = Preferences(defaults: MemoryDefaults())
        #expect(preferences.rules == AlertRules(leadMinutes: 5, ringsAtStart: true, repeatsUntilAnswered: false, isQuietInMeetings: true))
        #expect(preferences.sound == "Glass" && preferences.shakes && preferences.showsTitles && preferences.showsOverFullScreenApps)
        #expect(preferences.hiddenCalendars.isEmpty && !preferences.onlyWithLinkOrPeople && !preferences.preparesMeetingLens)
        #expect(preferences.menuBarStyle == .countdown)
    }

    @Test func remembersEveryChange() {
        let defaults = MemoryDefaults()
        let changed = Preferences(defaults: defaults)
        changed.leadMinutes = 15
        changed.ringsAtStart = false
        changed.repeatsUntilAnswered = true
        changed.isQuietInMeetings = false
        changed.shakes = false
        changed.sound = "Ping"
        changed.hiddenCalendars = ["a", "b"]
        changed.onlyWithLinkOrPeople = true
        changed.showsTitles = false
        changed.showsOverFullScreenApps = false
        changed.menuBarStyle = .countdownAndTitle
        changed.preparesMeetingLens = true

        let again = Preferences(defaults: defaults)
        #expect(again.rules == AlertRules(leadMinutes: 15, ringsAtStart: false, repeatsUntilAnswered: true, isQuietInMeetings: false))
        #expect(again.sound == "Ping" && !again.shakes && !again.showsTitles && !again.showsOverFullScreenApps)
        #expect(again.hiddenCalendars == ["a", "b"] && again.onlyWithLinkOrPeople && again.preparesMeetingLens)
        #expect(again.menuBarStyle == .countdownAndTitle)
    }

    @Test func remembersTheSoundWhileThereIsNone() {
        let defaults = MemoryDefaults()
        Preferences(defaults: defaults).sound = "Tink"
        Preferences(defaults: defaults).sound = nil
        #expect(Preferences(defaults: defaults).sound == nil)
        defaults.set(true, forKey: "AlertSoundEnabled")
        #expect(Preferences(defaults: defaults).sound == "Tink")
    }

    @Test func readsWhatTheOldVersionSaved() {
        let defaults = MemoryDefaults()
        defaults.set(false, forKey: "AlertSoundEnabled")
        defaults.set(false, forKey: "AlertSparksEnabled")
        defaults.set(10, forKey: "AlertLeadMinutes")
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.sound == nil && !preferences.shakes && preferences.leadMinutes == 10)
    }

    @Test func replacesWhatNobodyCanChooseAnyMore() {
        let defaults = MemoryDefaults()
        defaults.set(3, forKey: "AlertLeadMinutes")
        defaults.set("Basso", forKey: "AlertSoundName")
        defaults.set("bold", forKey: "MenuBarStyle")
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.leadMinutes == 5 && preferences.sound == "Glass" && preferences.menuBarStyle == .countdown)
    }
}
