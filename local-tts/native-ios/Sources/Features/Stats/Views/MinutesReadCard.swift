import Foundation
import SwiftUI

/// Mechanical flip-clock selected-day listening time. The two tiles remain a
/// single day-detail target while the goal action stays independently tappable.
struct MinutesReadCard: View {
    @ScaledMetric(relativeTo: .largeTitle) private var tileFontSize: CGFloat = 58
    let minutes: Int
    let goalMinutes: Int
    let action: () -> Void
    let onEditGoal: () -> Void

    private var clampedMinutes: Int { max(minutes, 0) }
    private var hours: Int { clampedMinutes / 60 }
    private var remainingMinutes: Int { clampedMinutes % 60 }

    var body: some View {
        VStack(spacing: 14) {
            Text("Daily Stats")
                .font(AppEditorialFont.regular(size: 33, relativeTo: .largeTitle))
                .foregroundStyle(BookShelfPalette.primaryText)
                .accessibilityAddTraits(.isHeader)

            Button(action: action) {
                HStack(spacing: 12) {
                    timeTile(value: hours, label: "HRS")
                    timeTile(value: remainingMinutes, label: "MIN")
                }
                .frame(maxWidth: 360)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressOpacity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "\(hours) hour\(hours == 1 ? "" : "s"), "
                    + "\(remainingMinutes) minute\(remainingMinutes == 1 ? "" : "s") read"
            )
            .accessibilityHint("Opens reading details for the selected day")

            Button(action: onEditGoal) {
                Text("Daily goal \(goalMinutes) min")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(BookShelfPalette.secondaryText)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
            }
            .padding(.top, -10)
            .buttonStyle(.pressOpacity)
            .accessibilityHint("Opens the daily goal editor")
        }
        .frame(maxWidth: .infinity)
    }

    private func timeTile(value: Int, label: String) -> some View {
        VStack(spacing: 7) {
            FlipClockTile(value: value, fontSize: tileFontSize, surfaceColor: .appBackground)

            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(BookShelfPalette.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    VStack(spacing: 28) {
        MinutesReadCard(minutes: 5, goalMinutes: 30, action: {}, onEditGoal: {})
        MinutesReadCard(minutes: 65, goalMinutes: 90, action: {}, onEditGoal: {})
    }
    .padding(20)
    .background(BookShelfPalette.background)
    .preferredColorScheme(.light)
}
