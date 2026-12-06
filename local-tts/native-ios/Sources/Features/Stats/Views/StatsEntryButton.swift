import SwiftUI

/// My Shelf's way into Stats: a dotted ring of today's goal progress that
/// slides the Stats page up. Owns its own model so only this button
/// re-renders when progress changes, not the shelf around it.
struct StatsEntryButton: View {
    let readingStats: ReadingStatsStore
    let coverURL: (UUID) -> URL?

    @StateObject private var model: TodayGoalProgressViewModel
    @State private var isPresented = false

    init(readingStats: ReadingStatsStore, coverURL: @escaping (UUID) -> URL?) {
        self.readingStats = readingStats
        self.coverURL = coverURL
        _model = StateObject(wrappedValue: TodayGoalProgressViewModel(store: readingStats))
    }

    var body: some View {
        Button { isPresented = true } label: {
            DottedProgressRing(
                progress: model.progress, diameter: 26, dotCount: 10, gapRatio: 2.4)
                // Matches the Add Books capsule's height beside it.
                .frame(width: 39, height: 39)
                .background(Color.white.opacity(0.75), in: Circle())
                .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.pressOpacity)
        .accessibilityLabel("Stats")
        .accessibilityValue("\(Int((model.progress * 100).rounded())) percent of today's goal")
        .accessibilityHint("Opens your reading stats")
        .task { await model.reload() }
        .fullScreenCover(isPresented: $isPresented, onDismiss: reload) {
            ReadingStatsView(
                readingStats: readingStats,
                coverURL: coverURL,
                onClose: { isPresented = false })
        }
    }

    // Reading may have happened while Stats was open.
    private func reload() {
        Task { await model.reload() }
    }
}
