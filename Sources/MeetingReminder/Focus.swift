import AppKit

/// The card needs the keyboard for Escape, and Settings makes this the active app. When they close,
/// macOS would leave the keyboard with the pill, and what people type would go nowhere.
@MainActor
enum Focus {
    /// Goes back to our own open window, or else to the app that was in front before.
    static func giveBack() {
        // The card gets the keyboard without making this the app in front.
        guard NSWorkspace.shared.frontmostApplication == .current else { return NSApp.deactivate() }
        if let window = NSApp.windows.first(where: { $0.isVisible && $0.styleMask.contains(.titled) }) {
            window.makeKey()
        } else {
            NSApp.hide(nil)
        }
    }
}
