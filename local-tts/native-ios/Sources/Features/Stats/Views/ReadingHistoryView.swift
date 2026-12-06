import SwiftUI

/// A year of contributions plus the streak — the Stats page's second face,
/// swapped in place rather than presented as a sheet.
struct ReadingHistoryView: View {
    let days: [DayActivity]
    let currentStreak: Int
    let coverURL: (UUID) -> URL?
    /// The view model resolves a day; this view only owns which one is open.
    let loadDetail: (Date) async -> DayDetail?

    @State private var dayDetail: DayDetail?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                titleRow

                if days.isEmpty {
                    emptyState
                } else {
                    ContributionGraphView(days: days) { day in
                        Task { dayDetail = await loadDetail(day) }
                    }
                }

                Text("Each dot is a day. The darker it is, the longer you read.")
                    .font(AppTextStyle.label.font)
                    .foregroundStyle(Color.appSecondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $dayDetail) { detail in
            DayDetailView(detail: detail, coverURL: coverURL)
        }
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Last 12 Months")
                .font(AppEditorialFont.regular(size: 26, relativeTo: .title))
                .foregroundStyle(Color.appPrimaryText)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Text("\(currentStreak)")
                    .font(.system(size: 22, weight: .medium, design: .serif))
                    .foregroundStyle(Color.appPrimaryText)
                    .contentTransition(.numericText())
                    .monospacedDigit()

                StreakFlame()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "\(currentStreak) day\(currentStreak == 1 ? "" : "s") streak")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Text("No reading activity yet")
                .font(AppTextStyle.body.font)
                .foregroundStyle(Color.appPrimaryText)
            Text("Finish listening to a page and it'll show up here.")
                .font(AppTextStyle.label.font)
                .foregroundStyle(Color.appSecondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

/// Coral gradient and film grain masked to `flame.fill`.
private struct StreakFlame: View {
    var height: CGFloat = 28

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.tabSelected, Color.tabSelected.opacity(0.7)],
                startPoint: .top,
                endPoint: .bottom)

            TiledFilmGrain(color: Color.appPrimaryText, bottomBoost: 0.4)
                .blendMode(.softLight)
        }
        .mask {
            Image(systemName: "flame.fill")
                .resizable()
                .scaledToFit()
        }
        .frame(width: height * 0.84, height: height)
        .accessibilityHidden(true)
    }
}
