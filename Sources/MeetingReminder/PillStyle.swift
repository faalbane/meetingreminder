import SwiftUI

/// The colors of the pill. It looks the same in light and dark mode, so none of them change.
enum PillStyle {
    static let mint = Color(red: 0.45, green: 0.95, blue: 0.80)
    static let gold = Color(red: 1.00, green: 0.78, blue: 0.30)
    static let coral = Color(red: 1.00, green: 0.50, blue: 0.44)
    static let quiet = Color.white.opacity(0.68)
    static let glass = LinearGradient(
        colors: [Color(red: 0.12, green: 0.14, blue: 0.26).opacity(0.84), Color(red: 0.05, green: 0.06, blue: 0.14).opacity(0.90)],
        startPoint: .top, endPoint: .bottom
    )

    static func color(for urgency: Countdown.Urgency) -> Color {
        switch urgency {
        case .calm: mint
        case .soon: gold
        case .now: coral
        }
    }
}

/// The small round buttons on the pill and in the card.
struct CapsuleButtonStyle: ButtonStyle {
    let fill: Color
    let text: Color

    /// White on this blue has a contrast of 5 to 1. On the system's blue it is less than 4.
    static let main = CapsuleButtonStyle(fill: Color(red: 0.13, green: 0.41, blue: 0.93), text: .white)
    static let quiet = CapsuleButtonStyle(fill: .primary.opacity(0.10), text: .primary)
    static let answer = CapsuleButtonStyle(fill: PillStyle.gold, text: Color(red: 0.16, green: 0.10, blue: 0))

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(text)
            .padding(.horizontal, 11)
            .frame(height: 25)
            .background(fill, in: Capsule())
            .brightness(configuration.isPressed ? -0.12 : 0)
            .contentShape(Capsule())
    }
}

/// Where a link goes. A long host is cut at the front, because its end says whose it is.
struct PlaceText: View {
    let link: MeetingLink

    var body: some View {
        Text(link.place).lineLimit(1).truncationMode(.head)
    }
}

/// Opens a meeting's link. It only says "Join" when the link is known to lead into a call.
struct JoinButton: View {
    let link: MeetingLink
    let title: String
    var isMain = true
    let join: () -> Void

    var body: some View {
        Button(link.action, action: join)
            .buttonStyle(isMain && link.service != nil ? CapsuleButtonStyle.main : .quiet)
            .help(help)
            .accessibilityLabel(help)
    }

    var help: String {
        link.service.map { "Join \(title) with \($0)" } ?? "Open \(link.place)"
    }
}

