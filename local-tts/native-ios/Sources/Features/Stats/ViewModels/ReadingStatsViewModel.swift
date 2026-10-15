import Foundation

/// Loads and aggregates reading sessions for today's gauge, the year graph,
/// the streak and day detail. The only `ObservableObject` in this
/// feature — everything below it (`ReadingStatsStore`/
/// `ReadingStatsStorageActor`) is plain/actor-isolated, so this is also the
/// only place `@Published` state exists here.
///
/// SwiftData has no raw `GROUP BY` (see `ReadingStatsStore`'s own note) —
/// this does the day-bucketing in Swift over rows already filtered/fetched
/// by the background actor.
@MainActor
final class ReadingStatsViewModel: ObservableObject {
    /// Every day in the rolling window, oldest first, today last. Seeded with
    /// zero-activity placeholders so nothing pops in once `reload()` resolves.
    @Published private(set) var days: [DayActivity] = []
    @Published private(set) var selectedDayDetail: DayDetail?
    /// Consecutive goal-met days ending at (or just before, if today hasn't
    /// met it yet) today. Computed purely over `days`, so it's capped by
    /// `windowMonths` — a 400-day streak inside a 12-month window reports as
    /// at most ~366. Widening the cap means widening the fetch.
    @Published private(set) var currentStreak: Int = 0
    /// Dated history of goal edits — see `DailyGoalSchedule` for why this
    /// isn't one current number. Published so the editor's own displayed
    /// value tracks it.
    @Published private(set) var goalSchedule: DailyGoalSchedule

    private let store: ReadingStatsStore
    private let calendar: Calendar

    /// How far back the graph reaches, and so how far the streak can count.
    private static let windowMonths = 12

    init(store: ReadingStatsStore, calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
        goalSchedule = DailyGoalStore.load()
        // Seeded here so it uses the injected calendar before `reload()` resolves.
        days = Self.emptyWindowDays(calendar: calendar, schedule: goalSchedule)
    }

    /// The goal that applies to today — what the editor opens on and what
    /// the minutes display's goal action shows.
    var currentGoalMinutes: Int {
        goalSchedule.goalMinutes(on: calendar.startOfDay(for: Date()))
    }

    /// Records a new goal from today onward and re-derives everything that
    /// depends on it. Deliberately re-stamps the existing `days` rather than
    /// re-fetching: the sessions behind them haven't changed, only how each
    /// day is judged, so this stays synchronous and the page updates live
    /// underneath the (transparent) editor sheet.
    func setGoal(_ minutes: Int) {
        var schedule = goalSchedule
        schedule.setGoal(minutes, from: calendar.startOfDay(for: Date()))
        guard schedule != goalSchedule else { return }
        goalSchedule = schedule
        DailyGoalStore.save(schedule)

        days = days.map { activity in
            DayActivity(
                day: activity.day,
                listenedSeconds: activity.listenedSeconds,
                pagesCompleted: activity.pagesCompleted,
                goalSeconds: schedule.goalSeconds(on: activity.day))
        }
        currentStreak = Self.computeStreak(days, calendar: calendar)
    }

    /// Every day in the rolling window ending today. The range is
    /// calendar-based rather than a fixed day count, so month lengths and
    /// daylight-saving transitions remain correct.
    func reload() async {
        guard let range = Self.windowRange(calendar: calendar) else { return }
        let windowDays = Self.daysInWindow(calendar: calendar)
        guard !windowDays.isEmpty else { return }

        let sessions = await store.sessions(from: range.start, to: range.endExclusive)

        var listenedByDay: [Date: Double] = [:]
        var completedByDay: [Date: Int] = [:]
        for session in sessions {
            let day = calendar.startOfDay(for: session.startedAt)
            listenedByDay[day, default: 0] += session.listenedSeconds
            if session.pageCompleted {
                completedByDay[day, default: 0] += 1
            }
        }

        let activity = windowDays.map { day in
            DayActivity(
                day: day,
                listenedSeconds: listenedByDay[day] ?? 0,
                pagesCompleted: completedByDay[day] ?? 0,
                // Each day is judged against the goal that was in effect on
                // *that* day, not today's — see `DailyGoalSchedule`.
                goalSeconds: goalSchedule.goalSeconds(on: day))
        }
        days = activity
        currentStreak = Self.computeStreak(activity, calendar: calendar)
    }

    /// Placeholder shape for `days`' synchronous seed — every day of the
    /// rolling window at zero activity, so `reload()` swaps in new values
    /// for the exact same set of cells rather than changing the item count.
    private static func emptyWindowDays(
        calendar: Calendar, schedule: DailyGoalSchedule
    ) -> [DayActivity] {
        daysInWindow(calendar: calendar).map { day in
            DayActivity(
                day: day, listenedSeconds: 0, pagesCompleted: 0,
                goalSeconds: schedule.goalSeconds(on: day))
        }
    }

    private static func windowRange(
        calendar: Calendar, now: Date = Date()
    ) -> (start: Date, endExclusive: Date)? {
        let today = calendar.startOfDay(for: now)
        guard
            let start = calendar.date(byAdding: .month, value: -windowMonths, to: today),
            let endExclusive = calendar.date(byAdding: .day, value: 1, to: today)
        else { return nil }
        return (start, endExclusive)
    }

    private static func daysInWindow(calendar: Calendar) -> [Date] {
        guard let range = windowRange(calendar: calendar) else { return [] }
        var days: [Date] = []
        var cursor = range.start
        while cursor < range.endExclusive {
            days.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return days
    }

    /// Walks backward from the most recent day. Today not having met the
    /// goal yet doesn't break the streak — it's still in progress, not a
    /// miss — so counting starts at yesterday in that case; any other day
    /// short of the goal ends the count immediately.
    private static func computeStreak(_ days: [DayActivity], calendar: Calendar) -> Int {
        guard !days.isEmpty else { return 0 }
        var streak = 0
        var index = days.count - 1
        if !days[index].meetsGoal {
            index -= 1
        }
        while index >= 0, days[index].meetsGoal {
            streak += 1
            index -= 1
        }
        return streak
    }

    func selectDay(_ day: Date) async {
        selectedDayDetail = await detail(for: day)
    }

    /// `selectDay` without publishing, for a caller that owns which day is open.
    func detail(for day: Date) async -> DayDetail? {
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
        let sessions = await store.sessions(from: dayStart, to: dayEnd)

        let byProject = Dictionary(grouping: sessions, by: \.projectID)
        let rows =
            byProject
            .map { projectID, projectSessions -> DayDetailBookRow in
                DayDetailBookRow(
                    projectID: projectID,
                    bookTitle: projectSessions.first?.bookTitle ?? "Untitled",
                    pagesCompleted: projectSessions.filter(\.pageCompleted).count,
                    listenedSeconds: projectSessions.reduce(0) { $0 + $1.listenedSeconds },
                    voiceNames: Array(Set(projectSessions.map(\.voiceName))).sorted())
            }
            .sorted { $0.listenedSeconds > $1.listenedSeconds }

        return DayDetail(
            day: dayStart,
            totalListenedSeconds: sessions.reduce(0) { $0 + $1.listenedSeconds },
            totalPagesCompleted: sessions.filter(\.pageCompleted).count,
            books: rows)
    }

    func clearSelectedDay() {
        selectedDayDetail = nil
    }
}
