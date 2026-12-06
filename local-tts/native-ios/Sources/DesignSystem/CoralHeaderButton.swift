import SwiftUI

/// Compact coral header action — My Shelf's Add Books button.
struct CoralHeaderButton<Icon: View>: View {
    let action: () -> Void
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        Button(action: action) {
            icon()
                .frame(width: 66, height: 39)
                .contentShape(Capsule())
        }
        .buttonStyle(.pressOpacity)
        .background(Color.tabSelected, in: Capsule())
        .shadow(color: Color.tabSelected.opacity(0.24), radius: 7, y: 5)
    }
}
