import Combine
import Foundation

/// Owns first-run persistence and the ordered onboarding route, never playback state.
@MainActor
final class AppCoordinator: ObservableObject {
    @Published private(set) var isSplashVisible = true
    @Published private(set) var onboardingStep: OnboardingStep?

    private static let completionKey = "onboarding.completed.v1"
    private let defaults: UserDefaults
    private let steps: [OnboardingStep]
    private var stepIndex = 0

    var blocksMainContent: Bool { isSplashVisible || onboardingStep != nil }

    init(
        defaults: UserDefaults = .standard,
        configuration: OnboardingConfiguration = .initial
    ) {
        precondition(!configuration.steps.isEmpty, "Onboarding needs at least one step")
        self.defaults = defaults
        steps = configuration.steps
        onboardingStep = defaults.bool(forKey: Self.completionKey) ? nil : steps[0]
    }

    func finishSplash() {
        isSplashVisible = false
    }

    func advanceOnboarding() {
        guard !isSplashVisible, onboardingStep != nil else { return }
        let next = stepIndex + 1
        if steps.indices.contains(next) {
            stepIndex = next
            onboardingStep = steps[next]
        } else {
            // Completion belongs to the final action, not merely viewing the welcome page.
            defaults.set(true, forKey: Self.completionKey)
            onboardingStep = nil
        }
    }

    func goBackInOnboarding() {
        guard !isSplashVisible, onboardingStep != nil, stepIndex > 0 else { return }
        stepIndex -= 1
        onboardingStep = steps[stepIndex]
    }

    /// Temporary Settings test hook. Replays immediately after the drawer closes.
    func restartOnboarding() {
        defaults.removeObject(forKey: Self.completionKey)
        stepIndex = 0
        onboardingStep = steps[0]
    }
}
