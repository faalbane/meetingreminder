import SwiftUI

/// Shakes a view once each time `count` goes up by one, and lets the shake fade out.
struct Shake: GeometryEffect {
    var count: Double

    var animatableData: Double {
        get { count }
        set { count = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let progress = count - count.rounded(.down)
        let strength = progress == 0 ? 0 : 1 - progress
        let swing = sin(progress * .pi * 8) * strength
        let hop = abs(sin(progress * .pi * 4)) * strength
        return ProjectionTransform(
            CGAffineTransform(translationX: size.width / 2 + swing * 8, y: size.height / 2 - hop * 3)
                .rotated(by: swing * 0.03)
                .translatedBy(x: -size.width / 2, y: -size.height / 2)
        )
    }
}
