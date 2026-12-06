import Foundation

/// Today's progress toward the daily goal, for My Shelf's Stats button.
/// Builds a `DayActivity` so the ring and the Stats gauge share one formula.
@MainActor
final class TodayGoalProgressViewModel: ObservableObject {
    @Published private(set) var progress: Double = 0

    private let store: ReadingStatsStore
    private let calendar: Calendar

    init(store: ReadingStatsStore, calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
    }

    func reload() async {
        let today = calendar.startOfDay(for: Date())
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return }
        let sessions = await store.sessions(from: today, to: tomorrow)

        progress = DayActivity(
            day: today,
            listenedSeconds: sessions.reduce(0) { $0 + $1.listenedSeconds },
            pagesCompleted: sessions.filter(\.pageCompleted).count,
            goalSeconds: DailyGoalStore.load().goalSeconds(on: today)
        ).goalProgress
    }
}
