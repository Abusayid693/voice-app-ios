import SwiftUI

/// Feature screens emit Continue; the coordinator chooses the next route.
struct OnboardingFlowView: View {
    let step: OnboardingStep
    let isActive: Bool
    let onContinue: () -> Void
    let onBack: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isJourneyShown: Bool { step == .appJourney }

    var body: some View {
        ZStack {
            // Keep the retained shelf covered while the routes move.
            Color.appBackground.ignoresSafeArea()

            // Stays mounted under the journey, like a navigation stack's root:
            // removing it is what made it fade out and replay its entrance on Back.
            HomeStartView(
                isActive: isActive,
                isCovered: isJourneyShown,
                onContinue: { navigate(onContinue) })
                .visualEffect { [isJourneyShown, reduceMotion] content, proxy in
                    content.offset(x: isJourneyShown && !reduceMotion ? -proxy.size.width * 0.3 : 0)
                }

            if isJourneyShown {
                AppJourneyView(
                    onClose: { navigate(onBack) },
                    onCompletion: onContinue,
                    closeAccessibilityLabel: "Return to welcome",
                    completionAccessibilityHint: "Finish the introduction and open My Shelf")
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                    .zIndex(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(!isActive)
        .allowsHitTesting(isActive)
    }

    private func navigate(_ action: () -> Void) {
        withAnimation(.smooth(duration: 0.38)) { action() }
    }
}
