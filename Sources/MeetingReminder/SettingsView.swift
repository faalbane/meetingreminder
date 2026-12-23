import SwiftUI

struct SettingsView: View {
    static let width: CGFloat = 480

    @ObservedObject var monitor: MeetingMonitor
    @ObservedObject var preferences: Preferences
    @ObservedObject var pill: PillController
    let showWelcome: () -> Void

    var body: some View {
        Form {
            Section("Alerts") { alerts }
            Section("Countdown") { countdown }
            Section("Meetings") { meetings }
            if monitor.problem != .noAccount {
                CalendarSections(calendars: monitor.contents?.calendars ?? [], hidden: $preferences.hiddenCalendars)
            }
            Section("General") {
                OpenAtLogin()
                MeetingLensRow(isOn: $preferences.preparesMeetingLens)
            }
            Section {} footer: { NextUpFooter() }
        }
        .formStyle(.grouped)
        .frame(width: Self.width)
        .frame(minHeight: 420, maxHeight: .infinity)
    }

    @ViewBuilder
    private var alerts: some View {
        Picker("Ring before a meeting", selection: $preferences.leadMinutes) {
            ForEach(Preferences.leadTimes, id: \.self) { Text($0 == 1 ? "1 minute" : "\($0) minutes") }
        }
        Toggle("Ring again when it starts", isOn: $preferences.ringsAtStart)
        Toggle(isOn: $preferences.repeatsUntilAnswered) {
            Text("Repeat until I respond")
            Text("Otherwise it rings three times.").foregroundStyle(Color.softText)
        }
        Picker("Sound", selection: $preferences.sound) {
            Text("None").tag(String?.none)
            Divider()
            ForEach(SystemBell.sounds, id: \.self) { Text($0).tag(String?.some($0)) }
        }
        .onChange(of: preferences.sound) { monitor.playSound() }
        Toggle(isOn: $preferences.isQuietInMeetings) {
            Text("No sound during another meeting")
            Text("The countdown still lights up.").foregroundStyle(Color.softText)
        }
        Toggle("Shake and throw sparks", isOn: $preferences.shakes)
        LabeledContent("See and hear it") {
            if monitor.plan.alert == .preview {
                Button("Stop preview", action: monitor.answer)
            } else {
                Button("Preview alert", action: monitor.startPreview)
            }
        }
    }

    @ViewBuilder
    private var countdown: some View {
        Toggle("Show floating countdown", isOn: $pill.isShown)
        Toggle("Show it over full-screen apps", isOn: $preferences.showsOverFullScreenApps)
        Picker("In the menu bar", selection: $preferences.menuBarStyle) {
            Text("Icon only").tag(Preferences.MenuBarStyle.icon)
            Text("Countdown").tag(Preferences.MenuBarStyle.countdown)
            Text("Countdown and title").tag(Preferences.MenuBarStyle.countdownAndTitle)
        }
        Toggle(isOn: $preferences.showsTitles) {
            Text("Show meeting titles")
            Text("Turn this off to share your screen. The countdown stays, and nobody sees what the meeting is about.").foregroundStyle(Color.softText)
        }
    }

    @ViewBuilder
    private var meetings: some View {
        if let problem = monitor.problem {
            VStack(alignment: .leading, spacing: 6) {
                Text(problem.title).font(.headline)
                Text(problem.text).foregroundStyle(Color.softText)
                if let button = problem.button { Button(button) { problem.fix(showWelcome: showWelcome) } }
            }
        }
        Toggle(isOn: $preferences.onlyWithLinkOrPeople) {
            Text("Only events with a link or other people")
            Text("Leaves out things like focus time.").foregroundStyle(Color.softText)
        }
    }
}

/// A switch for every calendar, under the account it belongs to.
private struct CalendarSections: View {
    let calendars: [MeetingCalendar]
    @Binding var hidden: Set<String>

    var body: some View {
        ForEach(Dictionary(grouping: calendars, by: \.account).sorted { $0.key < $1.key }, id: \.key) { account, calendars in
            Section(account.isEmpty ? "Calendars" : "Calendars in \(account)") {
                ForEach(calendars) { calendar in
                    Toggle(isOn: Binding(
                        get: { !hidden.contains(calendar.id) },
                        set: { isOn in if isOn { hidden.remove(calendar.id) } else { hidden.insert(calendar.id) } }
                    )) {
                        Label { Text(calendar.name) } icon: { Image(systemName: "circle.fill").foregroundStyle(calendar.color) }
                    }
                }
            }
        }
    }
}

private struct MeetingLensRow: View {
    @Binding var isOn: Bool

    var body: some View {
        if MeetingLens.isInstalled {
            Toggle("When I join, get MeetingLens ready to take notes", isOn: $isOn)
        } else {
            #if !APPSTORE
            HStack(spacing: 4) {
                Text("Want notes from your calls?").foregroundStyle(Color.softText)
                Link("See MeetingLens", destination: MeetingLens.page)
            }
            .font(.callout)
            #endif
        }
    }
}
