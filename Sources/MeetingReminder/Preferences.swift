import Combine
import Foundation

/// What the person has chosen in Settings. Every change is saved at once.
@MainActor
final class Preferences: ObservableObject {
    enum MenuBarStyle: String, CaseIterable {
        case icon, countdown, countdownAndTitle
    }

    static let leadTimes = [1, 2, 5, 10, 15]

    @Published var leadMinutes: Int { didSet { save(leadMinutes, .leadMinutes) } }
    @Published var ringsAtStart: Bool { didSet { save(ringsAtStart, .ringsAtStart) } }
    @Published var repeatsUntilAnswered: Bool { didSet { save(repeatsUntilAnswered, .repeatsUntilAnswered) } }
    @Published var isQuietInMeetings: Bool { didSet { save(isQuietInMeetings, .isQuietInMeetings) } }
    @Published var shakes: Bool { didSet { save(shakes, .shakes) } }
    /// Nil for no sound.
    @Published var sound: String? {
        didSet {
            save(sound != nil, .hasSound)
            if let sound { save(sound, .sound) }
        }
    }

    @Published var hiddenCalendars: Set<String> { didSet { save(hiddenCalendars.sorted(), .hiddenCalendars) } }
    @Published var onlyWithLinkOrPeople: Bool { didSet { save(onlyWithLinkOrPeople, .onlyWithLinkOrPeople) } }

    @Published var showsTitles: Bool { didSet { save(showsTitles, .showsTitles) } }
    @Published var showsOverFullScreenApps: Bool { didSet { save(showsOverFullScreenApps, .showsOverFullScreenApps) } }
    @Published var menuBarStyle: MenuBarStyle { didSet { save(menuBarStyle.rawValue, .menuBarStyle) } }
    @Published var preparesMeetingLens: Bool { didSet { save(preparesMeetingLens, .preparesMeetingLens) } }

    let defaults: UserDefaults

    /// The first five are names from before version 1.0.
    private enum Key: String {
        case leadMinutes = "AlertLeadMinutes"
        case hasSound = "AlertSoundEnabled"
        case sound = "AlertSoundName"
        case shakes = "AlertSparksEnabled"
        case isQuietInMeetings = "AlertMuteDuringOtherMeetings"
        case ringsAtStart = "AlertAtStart"
        case repeatsUntilAnswered = "AlertRepeats"
        case hiddenCalendars = "HiddenCalendars"
        case onlyWithLinkOrPeople = "OnlyWithLinkOrPeople"
        case showsTitles = "ShowTitles"
        case showsOverFullScreenApps = "ShowOverFullScreenApps"
        case menuBarStyle = "MenuBarStyle"
        case preparesMeetingLens = "PrepareMeetingLens"
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        func saved<Value>(_ key: Key, or standard: Value) -> Value {
            defaults.object(forKey: key.rawValue) as? Value ?? standard
        }
        let minutes = saved(.leadMinutes, or: 5)
        leadMinutes = Self.leadTimes.contains(minutes) ? minutes : 5
        ringsAtStart = saved(.ringsAtStart, or: true)
        repeatsUntilAnswered = saved(.repeatsUntilAnswered, or: false)
        isQuietInMeetings = saved(.isQuietInMeetings, or: true)
        shakes = saved(.shakes, or: true)
        let name = saved(.sound, or: "Glass")
        sound = saved(.hasSound, or: true) ? (SystemBell.sounds.contains(name) ? name : "Glass") : nil
        hiddenCalendars = Set(saved(.hiddenCalendars, or: [String]()))
        onlyWithLinkOrPeople = saved(.onlyWithLinkOrPeople, or: false)
        showsTitles = saved(.showsTitles, or: true)
        showsOverFullScreenApps = saved(.showsOverFullScreenApps, or: true)
        menuBarStyle = MenuBarStyle(rawValue: saved(.menuBarStyle, or: "")) ?? .countdown
        preparesMeetingLens = saved(.preparesMeetingLens, or: false)
    }

    var rules: AlertRules {
        AlertRules(leadMinutes: leadMinutes, ringsAtStart: ringsAtStart, repeatsUntilAnswered: repeatsUntilAnswered, isQuietInMeetings: isQuietInMeetings)
    }

    private func save(_ value: Any, _ key: Key) {
        defaults.set(value, forKey: key.rawValue)
    }
}
