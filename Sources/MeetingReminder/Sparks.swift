import SwiftUI

/// Sparks that fly off the pill's edge and fall.
struct Sparks: View {
    static let duration: TimeInterval = 1.4
    /// How far around the pill they fly.
    static let reach: CGFloat = 130

    struct Spark {
        let origin: CGPoint // from 0 to 1 across the pill
        let speed: CGVector
        let delay: Double
        let lifetime: Double
        let size: Double
        let color: Color
    }

    let sparks: [Spark]
    let elapsed: TimeInterval

    var body: some View {
        Canvas { context, size in
            let pill = CGRect(origin: .zero, size: size).insetBy(dx: Self.reach, dy: Self.reach)
            for spark in sparks {
                let age = elapsed - spark.delay
                guard age >= 0, age < spark.lifetime else { continue }
                let gravity = 190.0
                let fade = pow(1 - age / spark.lifetime, 1.3)
                let fall = spark.speed.dy + gravity * age
                let head = CGPoint(
                    x: pill.minX + pill.width * spark.origin.x + spark.speed.dx * age,
                    y: pill.minY + pill.height * spark.origin.y + spark.speed.dy * age + gravity * age * age / 2
                )
                let tail = CGPoint(x: head.x - spark.speed.dx * 0.06, y: head.y - fall * 0.06)
                let radius = spark.size * (1 - 0.5 * age / spark.lifetime)

                let line = StrokeStyle(lineWidth: radius * 1.3, lineCap: .round)
                context.stroke(Path { $0.addLines([tail, head]) }, with: .color(spark.color.opacity(fade * 0.8)), style: line)
                let glow = Gradient(colors: [spark.color.opacity(fade * 0.7), spark.color.opacity(0)])
                context.fill(circle(at: head, radius * 4), with: .radialGradient(glow, center: head, startRadius: 0, endRadius: radius * 4))
                context.fill(circle(at: head, radius), with: .color(.white.opacity(fade * 0.9)))
            }
        }
        .accessibilityHidden(true)
    }

    private func circle(at center: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    static func burst(using random: inout some RandomNumberGenerator) -> [Spark] {
        let colors = [Color(red: 1, green: 0.96, blue: 0.70), PillStyle.gold, Color(red: 1, green: 0.58, blue: 0.16), Color(red: 1, green: 0.38, blue: 0.22)]
        return (0..<54).map { number in
            let angle = Double.random(in: 0.04...0.96, using: &random) * .pi
            let speed = Double.random(in: 80...220, using: &random)
            return Spark(
                origin: CGPoint(x: .random(in: 0.02...0.98, using: &random), y: .random(in: 0...0.3, using: &random)),
                speed: CGVector(dx: cos(angle) * speed, dy: -sin(angle) * speed),
                delay: .random(in: 0...0.12, using: &random),
                lifetime: .random(in: 0.65...1.25, using: &random),
                size: .random(in: 1.4...3.0, using: &random),
                color: colors[number % colors.count]
            )
        }
    }
}

/// A window around the pill in which the sparks can fly. It is only there for as long as they do, and
/// every click goes through it.
@MainActor
final class SparksWindow {
    private var window: NSWindow?

    func burst(around pill: CGRect, over parent: NSWindow) {
        var random = SystemRandomNumberGenerator()
        let sparks = Sparks.burst(using: &random)
        let start = Date()
        close()

        let window = NSWindow(contentRect: pill.insetBy(dx: -Sparks.reach, dy: -Sparks.reach), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.ignoresMouseEvents = true
        window.canHide = false
        window.collectionBehavior = parent.collectionBehavior
        window.contentView = NSHostingView(rootView: TimelineView(.animation) { Sparks(sparks: sparks, elapsed: $0.date.timeIntervalSince(start)) })
        parent.addChildWindow(window, ordered: .above)
        self.window = window

        Task { [weak self, weak window] in
            try? await Task.sleep(for: .seconds(Sparks.duration))
            if self?.window === window { self?.close() }
        }
    }

    func close() {
        guard let window else { return }
        window.parent?.removeChildWindow(window)
        // Until the window is freed, its view would go on drawing sixty times a second.
        window.contentView = nil
        window.close()
        self.window = nil
    }
}
