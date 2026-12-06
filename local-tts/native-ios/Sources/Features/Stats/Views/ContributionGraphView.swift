import SwiftUI

/// GitHub-style contribution graph as a flat grid of dots, oldest first, 18
/// per row. Per-cell `Button`s rather than a `Canvas`, since each day needs
/// its own tap target; a tap reports that day through `onSelectDay`.
struct ContributionGraphView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let days: [DayActivity]
    let onSelectDay: (Date) -> Void

    private let cellSize: CGFloat = 11.2
    // 70% of the original 10pt — same value drives both row and column
    // gaps (the grid's own `spacing:` and each GridItem's), so they stay
    // equal per the "row spacing matches column spacing" rule this was
    // originally tuned to.
    private let cellSpacing: CGFloat = 7
    static let columnsPerRow = 18

    var body: some View {
        LazyVGrid(
            columns: Array(
                repeating: GridItem(.flexible(), spacing: cellSpacing), count: Self.columnsPerRow),
            spacing: cellSpacing
        ) {
            ForEach(days) { activity in
                cell(for: activity)
            }
        }
        .accessibilityLabel("Reading activity by day")
    }

    private func cell(for activity: DayActivity) -> some View {
        Button {
            onSelectDay(activity.day)
        } label: {
            Circle()
                .fill(Color.statsIntensity(level: activity.intensityLevel, colorScheme: colorScheme))
                .frame(width: cellSize, height: cellSize)
                // Wider tap target than the dot itself, without changing
                // row height — a taller frame here was the row spacing
                // bug: it pushed rows apart further than columns, since
                // column spacing only ever comes from the grid's own
                // `spacing`, never from cell content.
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: activity))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: activity.intensityLevel)
    }

    private func accessibilityLabel(for activity: DayActivity) -> String {
        let dateText = activity.day.formatted(date: .abbreviated, time: .omitted)
        guard activity.listenedSeconds > 0 else { return "\(dateText), no activity" }
        let minutes = Int(activity.listenedSeconds / 60)
        return
            "\(dateText), \(minutes) minute\(minutes == 1 ? "" : "s") listened, "
            + "\(activity.pagesCompleted) page\(activity.pagesCompleted == 1 ? "" : "s") completed"
    }
}

#Preview {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date())
    let days: [DayActivity] = (0..<64).map { offset in
        let day = calendar.date(byAdding: .day, value: -offset, to: today)!
        return DayActivity(
            day: day, listenedSeconds: Double([0, 120, 600, 1200, 2400].randomElement()!),
            pagesCompleted: Int.random(in: 0...4),
            goalSeconds: Double(DailyGoalSchedule.defaultGoalMinutes) * 60)
    }.reversed()
    return ContributionGraphView(days: days) { _ in }
        .padding()
        .background(Color.appBackground)
        .environment(\.colorScheme, .dark)
}
