import SwiftUI

/// Today's goal progress, presented full-screen from My Shelf's header; the
/// calendar button swaps the content for `ReadingHistoryView` in place.
struct ReadingStatsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var viewModel: ReadingStatsViewModel
    @State private var isGoalSheetPresented = false
    @State private var page: Page = .today
    @State private var isContentRevealed = false
    /// Owned here: the page swap removes the gauge, which would replay its entrance.
    @State private var hasPlayedGaugeEntrance = false

    private enum Page { case today, history }
    let coverURL: (UUID) -> URL?
    let onClose: () -> Void

    init(
        readingStats: ReadingStatsStore,
        coverURL: @escaping (UUID) -> URL? = { _ in nil },
        onClose: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(wrappedValue: ReadingStatsViewModel(store: readingStats))
        self.coverURL = coverURL
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            Color.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Group {
                    switch page {
                    case .today: todayPage
                    case .history:
                        ReadingHistoryView(
                            days: viewModel.days,
                            currentStreak: viewModel.currentStreak,
                            coverURL: coverURL,
                            loadDetail: { await viewModel.detail(for: $0) })
                            .padding(.top, 56)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))

                actions
                    .padding(.horizontal, 28)
                    .padding(.bottom, 12)
                    .entranceReveal(isVisible: isContentRevealed, delay: 0.18)
            }
        }
        .overlay(alignment: .top) {
            headerBar
                .entranceReveal(isVisible: isContentRevealed, delay: 0.04)
        }
        .preferredColorScheme(.dark)
        .task {
            // The load supplies the frame the staggered reveal animates from.
            await viewModel.reload()
            guard !Task.isCancelled else { return }
            isContentRevealed = true
        }
        .sheet(
            item: Binding(
                get: { viewModel.selectedDayDetail },
                set: { newValue in if newValue == nil { viewModel.clearSelectedDay() } })
        ) { detail in
            DayDetailView(detail: detail, coverURL: coverURL)
        }
        .sheet(isPresented: $isGoalSheetPresented) {
            DailyGoalSheet(
                goalMinutes: viewModel.currentGoalMinutes,
                onSelect: { viewModel.setGoal($0) })
        }
    }

    private var todayPage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)

            Button {
                Task { await viewModel.selectDay(Date()) }
            } label: {
                DailyGoalGauge(
                    progress: todayActivity?.goalProgress ?? 0,
                    listenedSeconds: todayActivity?.listenedSeconds ?? 0,
                    goalMinutes: viewModel.currentGoalMinutes,
                    hasPlayedEntrance: $hasPlayedGaugeEntrance)
            }
            .buttonStyle(.pressOpacity)
            .accessibilityHint("Opens what you read today")
            .entranceReveal(isVisible: isContentRevealed, delay: 0)

            Divider()
                .overlay(Color.appPrimaryText.opacity(0.12))
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .entranceReveal(isVisible: isContentRevealed, delay: 0.06)

            todayCopy
                .padding(.horizontal, 28)
                .padding(.top, 30)
                .entranceReveal(isVisible: isContentRevealed, delay: 0.12)

            Spacer(minLength: 24)
        }
    }

    private var todayActivity: DayActivity? {
        let calendar = Calendar.autoupdatingCurrent
        return viewModel.days.last { calendar.isDateInToday($0.day) }
    }

    // MARK: Header

    private var headerBar: some View {
        HStack {
            Spacer(minLength: 0)
            circularButton(systemImage: "xmark", label: "Close Stats", action: onClose)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        // Softens the year's graph as it scrolls under the close button.
        .background {
            ProgressiveHeaderBlur()
                .padding(.bottom, -18)
                .ignoresSafeArea(edges: .top)
        }
    }

    @ViewBuilder
    private func circularButton(
        systemImage: String, label: String, action: @escaping () -> Void
    ) -> some View {
        let button = Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.appPrimaryText)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.pressOpacity)
        .accessibilityLabel(label)

        if #available(iOS 26.0, *) {
            button.glassEffect(.regular.interactive(), in: Circle())
        } else {
            button.background(Color.appSecondaryBackground, in: Circle())
        }
    }

    // MARK: Copy

    private var todayCopy: some View {
        VStack(spacing: 8) {
            Text("Today's Reading")
                .font(AppEditorialFont.regular(size: 28, relativeTo: .title))
                .foregroundStyle(Color.appPrimaryText)
                .accessibilityAddTraits(.isHeader)

            Text(headlineText)
                .font(AppEditorialFont.regular(size: 24, relativeTo: .title2))
                .foregroundStyle(Color.tabSelected)
                .contentTransition(.opacity)

            Text(supportingText)
                .font(.system(size: 15))
                .foregroundStyle(Color.appSecondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: remainingMinutes)
    }

    private var remainingMinutes: Int {
        let goalSeconds = Double(viewModel.currentGoalMinutes) * 60
        let remaining = goalSeconds - (todayActivity?.listenedSeconds ?? 0)
        return max(Int(ceil(remaining / 60)), 0)
    }

    private var headlineText: String {
        guard remainingMinutes > 0 else { return "Goal reached" }
        return "\(remainingMinutes) minute\(remainingMinutes == 1 ? "" : "s") to go"
    }

    private var supportingText: String {
        guard remainingMinutes > 0 else {
            return "You've hit your daily goal. Anything more is a bonus."
        }
        if (todayActivity?.listenedSeconds ?? 0) > 0 {
            return "You're on your way to reaching your daily goal."
        }
        return "You haven't read yet today. A few pages is all it takes."
    }

    // MARK: Actions

    private var actions: some View {
        HStack(spacing: 12) {
            Button {
                isGoalSheetPresented = true
            } label: {
                Text("ADJUST GOAL")
                    .tracking(1.1)
            }
            .buttonStyle(.primary)
            .accessibilityHint("Opens the daily goal editor")

            circularButton(
                systemImage: page == .today ? "calendar" : "chart.pie",
                label: page == .today ? "Reading history" : "Today"
            ) {
                withAnimation(.easeInOut(duration: 0.32)) {
                    page = page == .today ? .history : .today
                }
            }
            .accessibilityHint(
                page == .today ? "Shows your last year" : "Shows today")
        }
    }
}

#Preview {
    let dependencies = DependencyContainer()
    ReadingStatsView(readingStats: dependencies.readingStatsStore)
}
