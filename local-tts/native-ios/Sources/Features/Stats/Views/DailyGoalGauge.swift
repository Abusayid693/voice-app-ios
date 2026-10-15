import SwiftUI

/// Today's goal progress as a dotted ring, elapsed time at its centre.
/// The entrance plays once; the caller owns `hasPlayedEntrance` because a
/// page swap removes this view and would reset its own state.
struct DailyGoalGauge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 0...1, clamped here since nothing else validates it.
    let progress: Double
    let listenedSeconds: Double
    let goalMinutes: Int
    var diameter: CGFloat
    @Binding var hasPlayedEntrance: Bool

    private let dotCount = 60

    /// What the dots show; ramps to `clamped` so the ring fills on appear.
    @State private var litFraction: Double
    /// Starts at zero so the clock rolls up to the real figure.
    @State private var displayedSeconds: Double
    /// Set when the sweep closes the ring, so the glow lands on the last dot.
    @State private var isCelebrating: Bool

    /// A view recreated after the entrance starts at its final state.
    init(
        progress: Double,
        listenedSeconds: Double,
        goalMinutes: Int,
        diameter: CGFloat = 260,
        hasPlayedEntrance: Binding<Bool>
    ) {
        self.progress = progress
        self.listenedSeconds = listenedSeconds
        self.goalMinutes = goalMinutes
        self.diameter = diameter
        _hasPlayedEntrance = hasPlayedEntrance

        let settled = min(max(progress, 0), 1)
        let replaying = hasPlayedEntrance.wrappedValue
        _litFraction = State(initialValue: replaying ? settled : 0)
        _displayedSeconds = State(initialValue: replaying ? listenedSeconds : 0)
        _isCelebrating = State(initialValue: replaying && settled >= 1)
    }

    private var clamped: Double { min(max(progress, 0), 1) }
    private var litDotCount: Int { Int((Double(dotCount) * clamped).rounded()) }

    /// Continuous 0...1 so each dot fades up as the ramp reaches it.
    private func litAmount(at index: Int) -> Double {
        min(max(Double(dotCount) * litFraction - Double(index), 0), 1)
    }

    /// Per-dot delay is what staggers the fill; `withAnimation` around the
    /// fraction would fade every dot in parallel.
    private func fillDelay(at index: Int) -> Double {
        Double(min(index, litDotCount)) * 0.022
    }

    private let dotFadeDuration: Double = 0.3

    private var isComplete: Bool { clamped >= 1 }

    /// When the last lit dot finishes fading.
    private var entranceDuration: Double {
        fillDelay(at: max(litDotCount - 1, 0)) + dotFadeDuration
    }

    private var ringRadius: CGFloat { diameter * 0.46 }

    /// Divided by the full count: the ring closes, so the last dot neighbours the first.
    private var dotSpacing: CGFloat {
        2 * .pi * ringRadius / CGFloat(dotCount)
    }

    /// Derived from spacing, never hand-set, so dots can't overlap into a line.
    private var dotDiameter: CGFloat { dotSpacing / 1.5 }

    var body: some View {
        ZStack {
            // Halo on the ring's own path only; a page-wide bloom read as a smear.
            edgeGlow
                .opacity(isCelebrating ? 1 : 0)
                .allowsHitTesting(false)

            ForEach(0..<dotCount, id: \.self) { index in
                Circle()
                    .fill(Color.appPrimaryText.opacity(0.14))
                    .overlay {
                        Circle()
                            .fill(Color.tabSelected)
                            .opacity(litAmount(at: index))
                            .animation(
                                reduceMotion
                                    ? nil
                                    : .easeOut(duration: dotFadeDuration)
                                        .delay(fillDelay(at: index)),
                                value: litFraction)
                    }
                    .frame(width: dotDiameter, height: dotDiameter)
                    .offset(offset(at: index))
                    .shadow(
                        color: isCelebrating ? Color.tabSelected.opacity(0.45) : .clear,
                        radius: dotDiameter * 0.7)
            }

            VStack(spacing: 6) {
                Text(text(for: displayedSeconds))
                    .font(.system(size: diameter * 0.225, weight: .regular, design: .serif))
                    .foregroundStyle(Color.appPrimaryText)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: false))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                Text("of your \(goalMinutes)-minute goal")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.appSecondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: ringRadius * 1.5)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today's reading")
        .accessibilityValue("\(elapsedText) of your \(goalMinutes) minute goal")
        .task(id: clamped) { await playEntrance() }
    }

    /// Re-runs on progress change; a recreated view finds nothing left to do.
    private func playEntrance() async {
        // Plain write: the stagger lives on each dot's animation.
        litFraction = clamped

        guard !reduceMotion else {
            displayedSeconds = listenedSeconds
            celebrateIfNeeded(animated: false)
            if clamped > 0 { hasPlayedEntrance = true }
            return
        }

        // One `.numericText` roll, paced to land with the sweep.
        withAnimation(.easeOut(duration: 0.7)) {
            displayedSeconds = listenedSeconds
        }

        // Zero means data hasn't loaded; marking it played would skip the real entrance.
        guard clamped > 0 else { return }

        // Celebrate as the ring closes, not on the first frame.
        try? await Task.sleep(for: .seconds(entranceDuration))
        guard !Task.isCancelled else { return }
        celebrateIfNeeded(animated: true)
        hasPlayedEntrance = true
    }

    private func celebrateIfNeeded(animated: Bool) {
        guard isComplete, !isCelebrating else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.5)) { isCelebrating = true }
        } else {
            isCelebrating = true
        }
        DayCompletionFeedback.play()
    }

    /// A blurred stroke on the ring's path; no fill, so nothing to clip.
    private var edgeGlow: some View {
        Circle()
            .stroke(Color.tabSelected.opacity(0.5), lineWidth: dotDiameter * 1.1)
            .frame(width: ringRadius * 2, height: ringRadius * 2)
            .blur(radius: dotDiameter * 1.2)
    }

    /// Clockwise from 12 o'clock, so the ring fills the way a clock face does.
    private func offset(at index: Int) -> CGSize {
        let angle = Angle.degrees(-90 + 360 * Double(index) / Double(dotCount))
        return CGSize(
            width: CGFloat(cos(angle.radians)) * ringRadius,
            height: CGFloat(sin(angle.radians)) * ringRadius)
    }

    /// The real figure, for VoiceOver — never the mid-roll one.
    private var elapsedText: String { text(for: listenedSeconds) }

    private func text(for seconds: Double) -> String {
        let total = Int(max(seconds, 0))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}

#Preview {
    VStack(spacing: 40) {
        DailyGoalGauge(
            progress: 0.2, listenedSeconds: 60, goalMinutes: 5,
            hasPlayedEntrance: .constant(false))
        DailyGoalGauge(
            progress: 1, listenedSeconds: 1860, goalMinutes: 30,
            hasPlayedEntrance: .constant(false))
    }
    .padding(20)
    .background(Color.appBackground)
    .preferredColorScheme(.dark)
}
