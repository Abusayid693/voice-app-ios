import Foundation

/// Ordered launch-flow routes; add future setup steps here and to the flow view.
enum OnboardingStep: Hashable {
    case homeStart
    case appJourney
}

struct OnboardingConfiguration {
    let steps: [OnboardingStep]

    static let initial = OnboardingConfiguration(steps: [.homeStart, .appJourney])
}
