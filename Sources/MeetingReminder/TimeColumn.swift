import AppKit

extension [Meeting] {
    /// How wide the longest start time is. "9:30" and "12:30 PM" need very different room.
    func timeWidth(in font: NSFont) -> CGFloat {
        map { NSAttributedString(string: $0.startTime, attributes: [.font: font]).size().width }.max()?.rounded(.up) ?? 0
    }
}
