import AppKit

/// Whether anybody can see and hear this Mac's screen. macOS has no documented way to ask, but these
/// names have been the same for more than ten years.
enum ScreenLock {
    static let didUnlock = Notification.Name("com.apple.screenIsUnlocked")

    static var isLocked: Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        let isAnotherUserInFront = session[kCGSessionOnConsoleKey] as? Bool == false
        return isAnotherUserInFront || session["CGSSessionScreenIsLocked"] as? Bool == true
    }
}
