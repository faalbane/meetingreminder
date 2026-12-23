import SwiftUI

/// The switch, with the reason to turn it on.
struct OpenAtLogin: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LaunchAtLoginToggle()
            Text("Without this, nothing rings after a restart until you open the app.")
                .font(.caption)
                .foregroundStyle(Color.softText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
