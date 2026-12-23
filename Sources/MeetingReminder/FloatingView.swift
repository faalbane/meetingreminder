import SwiftUI

/// The pill, with its card on the side where there is room.
struct FloatingView: View {
    @ObservedObject var monitor: MeetingMonitor
    @ObservedObject var preferences: Preferences
    @ObservedObject var pill: PillController
    @ObservedObject var panel: FloatingPanel
    let showSettings: () -> Void
    let showWelcome: () -> Void

    var body: some View {
        let isLeft = panel.anchor == .bottomLeft || panel.anchor == .topLeft
        let isLow = panel.anchor == .bottomLeft || panel.anchor == .bottomRight
        VStack(alignment: isLeft ? .leading : .trailing, spacing: 8) {
            if isLow { card(growsFrom: isLeft ? .bottomLeading : .bottomTrailing) }
            PillView(monitor: monitor, preferences: preferences, pill: pill, showWelcome: showWelcome)
            if !isLow { card(growsFrom: isLeft ? .topLeading : .topTrailing) }
        }
        .padding(PillController.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: isLeft ? .leading : .trailing, vertical: isLow ? .bottom : .top))
        .background {
            Button("Close", action: pill.closeCard)
                .keyboardShortcut(.cancelAction)
                .hidden()
        }
    }

    @ViewBuilder
    private func card(growsFrom corner: UnitPoint) -> some View {
        if pill.isCardOpen {
            AgendaCard(monitor: monitor, join: pill.join, showSettings: showSettings, showWelcome: showWelcome)
                .transition(.scale(scale: 0.94, anchor: corner).combined(with: .opacity))
        }
    }
}
