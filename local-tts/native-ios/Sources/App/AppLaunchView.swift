import SwiftUI

/// Keeps the shelf warm while splash and first-run onboarding cover the root.
struct AppLaunchView: View {
    let app: AppEnvironment
    @StateObject private var coordinator = AppCoordinator()

    var body: some View {
        ZStack {
            RootTabView(app: app, onRestartOnboarding: coordinator.restartOnboarding)
                .allowsHitTesting(!coordinator.blocksMainContent)
                .accessibilityHidden(coordinator.blocksMainContent)

            if let step = coordinator.onboardingStep {
                OnboardingFlowView(
                    step: step,
                    isActive: !coordinator.isSplashVisible,
                    onContinue: coordinator.advanceOnboarding,
                    onBack: coordinator.goBackInOnboarding)
                    .zIndex(1)
            }

            if coordinator.isSplashVisible {
                SplashView(onFinished: coordinator.finishSplash)
                    .zIndex(2)
            }
        }
        .preferredColorScheme(coordinator.blocksMainContent ? .dark : nil)
    }
}
