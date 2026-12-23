import SwiftUI

/// The glass behind the pill and the card, with a shadow that does not darken the glass itself.
struct Glass: View {
    static let radius: CGFloat = 16
    static let shape = RoundedRectangle(cornerRadius: radius, style: .circular)

    var shadow = Color.black.opacity(0.35)
    var shadowRadius: CGFloat = 10

    var body: some View {
        Self.shape
            .shadow(color: shadow, radius: shadowRadius, y: 4)
            .mask {
                Rectangle()
                    .padding(-3 * shadowRadius)
                    .overlay { Self.shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .overlay { Blur() }
    }
}

/// Blurs what is behind the window. SwiftUI's own materials turn flat in a window that is not in front,
/// and the pill's never is.
private struct Blur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = Self.mask
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    private static var mask: NSImage {
        let radius = Glass.radius
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { area in
            NSBezierPath(roundedRect: area, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        return image
    }
}
