import SwiftUI

struct PillView: View {
    @ObservedObject var monitor: MeetingMonitor
    @ObservedObject var preferences: Preferences
    @ObservedObject var pill: PillController
    let showWelcome: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var shakes = 0.0
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 6) {
            summary
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.leading, 11)
                .dragsPanel(pill.panel, onClick: pill.toggleCard)
                .help(pill.isCardOpen ? "Close" : "Show today and tomorrow")
            if monitor.isAlerting {
                Button("OK", action: monitor.answer)
                    .buttonStyle(CapsuleButtonStyle.answer)
                    .help("Stop the alert")
            }
            action
        }
        .padding(.trailing, 12)
        .frame(width: pill.width, height: PillController.height)
        .background { background }
        .onHover { isHovered = $0 }
        .modifier(Shake(count: shakes))
        .onChange(of: monitor.rings) {
            guard preferences.shakes, !reducesMotion else { return }
            withAnimation(.easeOut(duration: 0.65)) { shakes += 1 }
        }
        .environment(\.colorScheme, .dark)
    }

    private var background: some View {
        ZStack {
            Glass(shadow: monitor.isAlerting ? PillStyle.gold.opacity(0.75) : .black.opacity(0.4), shadowRadius: monitor.isAlerting ? 14 : 9)
            Glass.shape.fill(PillStyle.glass)
            if monitor.isAlerting {
                Glass.shape.stroke(PillStyle.gold.opacity(0.7), lineWidth: 8).blur(radius: 7).clipShape(Glass.shape)
                Glass.shape.strokeBorder(PillStyle.gold, lineWidth: 2)
            } else {
                let light = [Color.white.opacity(isHovered ? 0.5 : 0.34), .white.opacity(0.08)]
                Glass.shape.strokeBorder(LinearGradient(colors: light, startPoint: .top, endPoint: .bottom))
            }
        }
    }

    @ViewBuilder
    private var summary: some View {
        if let meeting = monitor.plan.meeting {
            MeetingSummary(meeting: meeting, now: monitor.now, isAlerting: monitor.isAlerting)
        } else if let problem = monitor.problem {
            Notice(symbol: "calendar.badge.exclamationmark", color: PillStyle.gold, title: problem.title, text: nil)
        } else {
            Notice(symbol: "checkmark.circle", color: PillStyle.mint, title: monitor.emptyTitle, text: "today or tomorrow")
        }
    }

    @ViewBuilder
    private var action: some View {
        if let meeting = monitor.plan.meeting {
            if let link = meeting.link {
                JoinButton(link: link, title: meeting.title) { pill.join(meeting) }
            }
        } else if let problem = monitor.problem, problem.button != nil {
            Button("Fix") { problem.fix(showWelcome: showWelcome) }
                .buttonStyle(CapsuleButtonStyle.main)
                .help(problem.button ?? "")
        }
    }
}

/// The dial, the countdown and the title.
private struct MeetingSummary: View {
    let meeting: Meeting
    let now: Date
    let isAlerting: Bool

    var body: some View {
        let countdown = Countdown(start: meeting.start, now: now)
        let color = PillStyle.color(for: countdown.urgency)
        HStack(spacing: 9) {
            if countdown.isCounting {
                ClockDial(countdown: countdown, color: color).frame(width: 32, height: 32)
            } else {
                Image(systemName: "calendar").font(.system(size: 18)).foregroundStyle(color).frame(width: 32)
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(countdown.text(.pill))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(color)
                        .shadow(color: color.opacity(0.5), radius: 4)
                        .fixedSize()
                    details
                }
                Text(meeting.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(meeting.title), \(countdown.spoken)")
    }

    /// The time, and the service as long as there is room. For a link to somewhere else, its host is more
    /// important than the time.
    private var details: some View {
        Group {
            if let link = meeting.link, link.service == nil {
                PlaceText(link: link)
            } else {
                Text([meeting.startTime, isAlerting ? nil : meeting.link?.service].compactMap { $0 }.joined(separator: " · ")).lineLimit(1)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(PillStyle.quiet)
    }
}

private struct Notice: View {
    let symbol: String
    let color: Color
    let title: String
    let text: String?

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(color).frame(width: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                if let text { Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(PillStyle.quiet) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
