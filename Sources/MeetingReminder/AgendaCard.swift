import SwiftUI

/// Every meeting of today and tomorrow, or why there are none.
struct AgendaCard: View {
    @ObservedObject var monitor: MeetingMonitor
    let join: (Meeting) -> Void
    let showSettings: () -> Void
    let showWelcome: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if monitor.days.isEmpty {
                empty
            } else {
                ViewThatFits(in: .vertical) {
                    list
                    ScrollView { list }
                }
            }
        }
        .frame(width: PillController.cardWidth)
        .clipShape(Glass.shape)
        .background {
            ZStack {
                Glass(shadowRadius: 12)
                Glass.shape.fill(Color(nsColor: .windowBackgroundColor).opacity(0.82))
                Glass.shape.strokeBorder(.primary.opacity(0.12))
            }
        }
    }

    private var header: some View {
        HStack {
            Text(monitor.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Button(action: showSettings) {
                Image(systemName: "gearshape").font(.system(size: 13)).frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .padding(EdgeInsets(top: 10, leading: 16, bottom: 6, trailing: 10))
    }

    private var list: some View {
        let timeWidth = monitor.meetings.timeWidth(in: MeetingRow.timeFont)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(monitor.days) { day in
                Text(day.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.quietText)
                    .padding(EdgeInsets(top: 8, leading: 8, bottom: 2, trailing: 8))
                    .accessibilityAddTraits(.isHeader)
                ForEach(day.meetings) { meeting in
                    MeetingRow(meeting: meeting, now: monitor.now, isNext: meeting == monitor.plan.meeting, timeWidth: timeWidth) { join(meeting) }
                }
            }
        }
        .padding(EdgeInsets(top: 0, leading: 8, bottom: 10, trailing: 8))
    }

    private var empty: some View {
        let problem = monitor.problem
        return VStack(alignment: .leading, spacing: 8) {
            Text(problem?.title ?? "No meetings today or tomorrow").font(.system(size: 13, weight: .semibold))
            Text(problem?.text ?? "Is one missing? \(CalendarProblem.noAccount.text)")
                .font(.system(size: 12))
                .foregroundStyle(Color.quietText)
                .fixedSize(horizontal: false, vertical: true)
            if let button = (problem ?? .noAccount).button {
                Button(button) { (problem ?? .noAccount).fix(showWelcome: showWelcome) }
                    .buttonStyle(problem == nil ? CapsuleButtonStyle.quiet : .main)
                    .padding(.top, 4)
            }
        }
        .padding(EdgeInsets(top: 6, leading: 16, bottom: 16, trailing: 16))
    }
}

private struct MeetingRow: View {
    static let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)

    let meeting: Meeting
    let now: Date
    let isNext: Bool
    let timeWidth: CGFloat
    let join: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(meeting.startTime)
                .font(Font(Self.timeFont))
                .foregroundStyle(Color.quietText)
                .fixedSize()
                .frame(width: timeWidth, alignment: .trailing)
            RoundedRectangle(cornerRadius: 2)
                .fill(meeting.calendar.color)
                .frame(width: 4, height: 30)
                .help("Calendar: \(meeting.calendar.name)")
            VStack(alignment: .leading, spacing: 1) {
                Text(meeting.title).font(.system(size: 13, weight: .medium)).lineLimit(1).help(meeting.title)
                HStack(spacing: 4) {
                    if let link = meeting.link {
                        PlaceText(link: link)
                        Text("·").accessibilityHidden(true)
                    }
                    Text(length).fixedSize()
                }
                .font(.system(size: 11))
                .foregroundStyle(Color.quietText)
            }
            Spacer(minLength: 4)
            if let link = meeting.link { JoinButton(link: link, title: meeting.title, isMain: isNext, join: join) }
        }
        .padding(EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
        .background(isNext ? Color.primary.opacity(0.07) : .clear, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private var length: String {
        guard meeting.start <= now else {
            return Duration.seconds(meeting.duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
        }
        let endsToday = Calendar.autoupdatingCurrent.isDate(meeting.end, inSameDayAs: now)
        return "Now, until \(meeting.end.formatted(endsToday ? .dateTime.hour().minute() : .dateTime.month().day()))"
    }
}

extension Color {
    /// The system's secondary text color has too little contrast on glass in light mode.
    static let quietText = Color.primary.opacity(0.72)
}
