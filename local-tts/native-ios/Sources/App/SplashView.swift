import SwiftUI

/// The app's opening brand artwork on the plain app background.
///
/// Deliberately **not** a gate in front of `RootTabView` — the app root stays
/// mounted underneath (see `AppLaunchView`). On first use, removal uncovers
/// HomeStart; after onboarding, it uncovers the already-loaded shelf.
struct SplashView: View {
    /// Called after SwiftUI has held the launch handoff long enough to read.
    let onFinished: () -> Void

    private let minimumDisplayDuration: TimeInterval = 1.5

    var body: some View {
        ZStack(alignment: .center) {
            // Matches the `LaunchBackground` colour set, so launch hands off seamlessly.
            Color.appBackground
                .ignoresSafeArea()

            Image("BrandSkeleton")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: 180, height: 180)
                .accessibilityLabel("Listen Here")
                .accessibilityAddTraits(.isHeader)
        }
        // Deliberately no `.preferredColorScheme`, unlike About's own use of
        // its surface. Every colour here is a fixed value rather than a
        // semantic one, so the splash looks identical either way — and
        // forcing a scheme would hand the *window* a scheme change at the
        // exact moment the splash is removed.
        .task {
            try? await Task.sleep(for: .seconds(minimumDisplayDuration))
            guard !Task.isCancelled else { return }
            onFinished()
        }
    }
}

#Preview {
    SplashView(onFinished: {})
}
