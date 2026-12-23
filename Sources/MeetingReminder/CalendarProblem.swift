import AppKit

/// Why there is nothing to count down to, in the person's words, and what helps.
enum CalendarProblem: Equatable {
    case notAsked, refused, addOnly, restricted, noAccount

    init?(access: CalendarAccess) {
        switch access {
        case .granted: return nil
        case .notAsked: self = .notAsked
        case .refused: self = .refused
        case .addOnly: self = .addOnly
        case .restricted: self = .restricted
        }
    }

    var title: String {
        switch self {
        case .notAsked: "Calendar access needed"
        case .refused: "Calendar access is off"
        case .addOnly: "Calendar access is Add Only"
        case .restricted: "Calendar access is blocked"
        case .noAccount: "No calendar account yet"
        }
    }

    var text: String {
        switch self {
        case .notAsked: "Meeting Reminder needs to read your calendar to count down to your meetings."
        case .refused: "Meeting Reminder cannot see your meetings. Turn on Full Access for it in System Settings."
        case .addOnly: "Meeting Reminder may add events but not read them. Change it to Full Access in System Settings."
        case .restricted: "This Mac does not let apps read calendars. The person who manages it can change that."
        case .noAccount: "Google and Outlook calendars have to be added to this Mac once. Then your meetings show up here."
        }
    }

    /// Nil when there is nothing the person can do on this Mac.
    var button: String? {
        switch self {
        case .notAsked: "Set up"
        case .refused, .addOnly: "Open System Settings"
        case .restricted: nil
        case .noAccount: "Open Internet Accounts"
        }
    }

    @MainActor
    func fix(showWelcome: () -> Void) {
        switch self {
        case .notAsked: showWelcome()
        case .refused, .addOnly: SystemSettings.openCalendarAccess()
        case .restricted: break
        case .noAccount: SystemSettings.openInternetAccounts()
        }
    }
}

enum SystemSettings {
    static func openCalendarAccess() {
        open("com.apple.settings.PrivacySecurity.extension?Privacy_Calendars")
    }

    static func openInternetAccounts() {
        open("com.apple.Internet-Accounts-Settings.extension")
    }

    private static func open(_ page: String) {
        URL(string: "x-apple.systempreferences:\(page)").map { _ = NSWorkspace.shared.open($0) }
    }
}
