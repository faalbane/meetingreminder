import SwiftUI

/// A small clock. In the last hour the time that is left is a slice, from the minute hand to the start.
struct ClockDial: View {
    let countdown: Countdown
    let color: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 1.5
            func point(_ turn: Double, _ distance: Double) -> CGPoint {
                CGPoint(x: center.x + sin(turn * 2 * .pi) * radius * distance, y: center.y - cos(turn * 2 * .pi) * radius * distance)
            }
            func line(_ turn: Double, from inner: Double, to outer: Double, _ color: Color, width: Double) {
                let path = Path { $0.addLines([point(turn, inner), point(turn, outer)]) }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }

            let face = Path { $0.addArc(center: center, radius: radius, startAngle: .zero, endAngle: .degrees(360), clockwise: false) }
            context.fill(face, with: .color(.black.opacity(0.35)))
            context.stroke(face, with: .color(.white.opacity(0.25)), lineWidth: 1)

            let hands = Hands(at: countdown.now, in: countdown.calendar)
            if countdown.isInLastHour {
                let start = Hands(at: countdown.start, in: countdown.calendar)
                let from = Angle(degrees: hands.minute * 360 - 90)
                let to = Angle(degrees: (start.minute > hands.minute ? start.minute : start.minute + 1) * 360 - 90)
                let rim = Path { $0.addArc(center: center, radius: radius, startAngle: from, endAngle: to, clockwise: false) }
                var slice = rim
                slice.addLine(to: center)
                context.fill(slice, with: .color(color.opacity(0.35)))
                context.stroke(rim, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            for hour in 0..<12 where hour.isMultiple(of: 3) || !countdown.isInLastHour {
                line(Double(hour) / 12, from: 0.80, to: 0.86, .white.opacity(hour.isMultiple(of: 3) ? 0.8 : 0.4), width: 1)
            }
            line(hands.hour, from: 0, to: 0.48, .white, width: 2)
            line(hands.minute, from: 0, to: 0.74, .white, width: 1.5)
            if countdown.isInLastHour { line(hands.second, from: 0, to: 0.80, color, width: 0.8) }
            context.fill(Path(ellipseIn: CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3)), with: .color(color))
        }
        .accessibilityHidden(true)
    }
}

/// How far around the dial each hand is, from 0 to 1.
private struct Hands {
    let hour, minute, second: Double

    init(at time: Date, in calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: time)
        second = Double(parts.second ?? 0) / 60
        minute = (Double(parts.minute ?? 0) + second) / 60
        hour = (Double((parts.hour ?? 0) % 12) + minute) / 12
    }
}
