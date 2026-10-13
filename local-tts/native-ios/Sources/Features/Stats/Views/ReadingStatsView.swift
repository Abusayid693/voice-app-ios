import Hugeicons
import SwiftUI

/// The retained light Stats tab root: a day orb carousel, the selected day's
/// date and flip-clock listening time, then the global streak and 6-month
/// contribution graph.
///
/// The whole top half of the page describes **one selected day** —
/// `ReadingStatsViewModel.selectedDay` — which the carousel, caption, and
/// minutes display all read from and the carousel/graph can both move. See
/// `ReadingStatsViewModel` for how that day's numbers and the streak are
/// derived (SwiftData has no raw `GROUP BY`, so the day-bucketing happens
/// here in Swift over rows already filtered by the background actor).
struct ReadingStatsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @StateObject private var viewModel: ReadingStatsViewModel
    @State private var isGoalSheetPresented = false
    let refreshToken: Int
    let coverURL: (UUID) -> URL?

    init(
        readingStats: ReadingStatsStore,
        refreshToken: Int = 0,
        coverURL: @escaping (UUID) -> URL? = { _ in nil }
    ) {
        _viewModel = StateObject(wrappedValue: ReadingStatsViewModel(store: readingStats))
        self.refreshToken = refreshToken
        self.coverURL = coverURL
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BookShelfPalette.background
                    .ignoresSafeArea()

                GeometryReader { geometry in
                    ScrollView {
                        VStack(alignment: .leading, spacing: AppSpacing.betweenSections) {
                            statsHeader
                                .padding(.horizontal, -20)
                                // Reclaim the empty space beneath the curved header.
                                .padding(.bottom, -60)

                            MinutesReadCard(
                                minutes: Int(
                                    (viewModel.selectedDayActivity?.listenedSeconds ?? 0) / 60),
                                goalMinutes: viewModel.currentGoalMinutes,
                                action: {
                                    Task { await viewModel.selectDay(viewModel.selectedDay) }
                                },
                                onEditGoal: { isGoalSheetPresented = true })

                            monthsGraphSection
                            suggestionsFooter
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, geometry.safeAreaInsets.top + 55)
                        .padding(.bottom, 60)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea(edges: .top)
                }
            }
            .overlay(alignment: .topTrailing) {
                CoralHeaderButton(action: {
                    isGoalSheetPresented = true
                }) {
                    Hugeicons.filterHorizontal.image()
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color.white)
                        .frame(width: 22, height: 22)
                }
                .padding(.trailing, 10)
                .padding(.top, 4)
                .accessibilityLabel("Daily goal settings")
                .accessibilityHint("Change your daily reading goal")
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.light)
        .task(id: refreshToken) { await viewModel.reload() }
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

    private var statsHeader: some View {
        ZStack(alignment: .top) {
            StatsHeaderArc()
                .stroke(Color.tabSelected.opacity(0.55), lineWidth: 3)
                .frame(height: 64)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                DayOrbCarousel(
                    days: viewModel.days,
                    selectedDay: $viewModel.selectedDay)

                selectedDayCaption
                    .padding(.horizontal, 20)
            }
            .padding(.bottom, 88)
        }
        .frame(minHeight: 220, alignment: .top)
        .clipped()
        .overlay(alignment: .bottom) {
            StatsHeaderArcSurface()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.tabSelected.opacity(0.14), location: 0),
                            .init(color: Color.tabSelected.opacity(0.06), location: 0.45),
                            .init(color: .clear, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom)
                )
                .frame(height: 200)
                // Align with the 64pt arc surface without reserving layout space.
                .offset(y: 200 - 64)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private static let selectedDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMM"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private var selectedDayCaption: some View {
        return VStack(spacing: 2) {
            Text(selectedDayTitle)
                .font(AppEditorialFont.regular(size: 18, relativeTo: .headline))
                .foregroundStyle(BookShelfPalette.primaryText)
                .accessibilityAddTraits(.isHeader)
                // Whole-string crossfade — the date changes to an unrelated
                // string, so there's nothing for `.numericText()` to roll.
                .contentTransition(.opacity)
            Text(Self.weekdayFormatter.string(from: viewModel.selectedDay))
                .font(AppTextStyle.label.font)
                .foregroundStyle(BookShelfPalette.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: viewModel.selectedDay)
    }

    private var selectedDayTitle: String {
        let calendar = Calendar.autoupdatingCurrent
        if calendar.isDateInToday(viewModel.selectedDay) {
            return "Today"
        }
        if calendar.isDateInYesterday(viewModel.selectedDay) {
            return "Yesterday"
        }
        return Self.selectedDayFormatter.string(from: viewModel.selectedDay)
    }

    private var monthsGraphSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Last 6 months")
                .font(AppEditorialFont.regular(size: 20, relativeTo: .title3))
                .foregroundStyle(BookShelfPalette.primaryText)
                .padding(.bottom, -10)

            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text("Day Streak")
                    .font(AppTextStyle.rowTitle.font)
                    .foregroundStyle(BookShelfPalette.secondaryText)

                Spacer(minLength: 12)

                Text(streakLabel)
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(BookShelfPalette.primaryText)
                    .contentTransition(.numericText())
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.28),
                        value: viewModel.currentStreak)
            }

            if viewModel.days.isEmpty {
                emptyState
            } else {
                ContributionGraphView(
                    days: viewModel.days, selectedDay: viewModel.selectedDay
                ) { day in
                    viewModel.selectedDay = day
                }
            }
        }
    }

    private var streakLabel: String {
        "\(viewModel.currentStreak) \(viewModel.currentStreak == 1 ? "day" : "days")"
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("No reading activity yet")
                .font(AppTextStyle.body.font)
                .foregroundStyle(BookShelfPalette.primaryText)
            Text("Finish listening to a page and it'll show up here.")
                .font(AppTextStyle.label.font)
                .foregroundStyle(BookShelfPalette.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private var suggestionsFooter: some View {
        // Negative spacing pulls the visible label into the button's 38pt
        // touch frame rather than shrinking that target just to reduce the
        // optical gap between the two lines.
        VStack(spacing: -6) {
            Text("Can't find what you're looking for?")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(BookShelfPalette.primaryText.opacity(0.86))
                .multilineTextAlignment(.center)

            Button(action: openSuggestionEmail) {
                HStack(spacing: 10) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 14, weight: .regular))
                    Text("Send us suggestions")
                        .font(.system(size: 14, weight: .regular))
                }
                .foregroundStyle(Color.tabInactiveLight)
                .frame(minHeight: 38)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressOpacity)
            .accessibilityHint("Opens your mail app")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 30)
        .padding(.bottom, 14)
    }

    private func openSuggestionEmail() {
        var components = URLComponents(string: "mailto:abusayid693@gmail.com")
        components?.queryItems = [
            URLQueryItem(name: "subject", value: "App suggestion"),
            URLQueryItem(name: "body", value: "Hi Rehan,\n\nI would like to suggest:\n\n"),
        ]
        if let url = components?.url {
            openURL(url)
        }
    }
}

private struct StatsHeaderArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX - 2, y: rect.minY + 32))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX + 2, y: rect.minY + 32),
            control: CGPoint(x: rect.midX, y: rect.minY - 28))
        return path
    }
}

private struct StatsHeaderArcSurface: Shape {
    func path(in rect: CGRect) -> Path {
        var path = StatsHeaderArc().path(in: rect)
        path.addLine(to: CGPoint(x: rect.maxX + 2, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX - 2, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview {
    let dependencies = DependencyContainer()
    ReadingStatsView(readingStats: dependencies.readingStatsStore)
}
