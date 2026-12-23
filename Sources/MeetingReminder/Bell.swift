import AppKit

@MainActor
protocol Bell: AnyObject {
    func ring(_ sound: String)
    func stop()
}

/// Plays the sounds that come with macOS.
@MainActor
final class SystemBell: Bell {
    static let sounds = ["Blow", "Bottle", "Glass", "Hero", "Ping", "Pop", "Purr", "Submarine", "Tink"]

    private var playing: NSSound?

    func ring(_ sound: String) {
        stop()
        playing = NSSound(named: sound)
        playing?.play()
    }

    func stop() {
        playing?.stop()
        playing = nil
    }
}

/// For pictures of an alert.
@MainActor
final class SilentBell: Bell {
    func ring(_ sound: String) {}
    func stop() {}
}
