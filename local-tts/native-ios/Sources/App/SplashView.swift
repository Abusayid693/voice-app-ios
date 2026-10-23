import SwiftUI

/// The app's opening wordmark: "Listen" over "here" on the plain app
/// background, each line drawn as a left-to-right ink reveal.
///
/// Deliberately **not** a gate in front of `RootTabView` — the app root stays
/// mounted underneath (see `AppLaunchView`). On first use, its fade uncovers
/// HomeStart; after onboarding, it uncovers the already-loaded shelf.
///
/// It owns its whole choreography, including its own fade-out, rather than
/// the app root running a timer and animating the removal. Two reasons: how
/// long the ink takes is this view's business, and **a removal animated by
/// the caller could not be relied on** — the caller's `isSplashVisible` lives
/// on the `App` struct originally, where a `.transition` driven by `withAnimation`
/// did not reliably animate. Fading `opacity` here and only *then* calling
/// `onFinished` means the view is already invisible when it is removed, so
/// the dismissal looks the same however the caller takes it out of the tree.
struct SplashView: View {
    /// Called once the wordmark has drawn, held, and faded fully out. The
    /// caller just removes the view — there is nothing left to animate.
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isRevealed = false
    @State private var opacity: Double = 1

    /// Slower than `SignatureText`'s 1.15s default, and slower than About's
    /// use of it: there the signature is one element among several in a
    /// staggered entrance, while here it is the only thing on screen and is
    /// what the launch is actually for.
    private let inkDuration: TimeInterval = 2.0
    /// A beat after the last glyph fills, so the finished wordmark reads as a
    /// wordmark rather than being swept away the instant it completes.
    private let holdAfterInk: TimeInterval = 0.4
    private let fadeDuration: TimeInterval = 0.55
    /// Reduce Motion gets no reveal to wait on — `SignatureText` draws itself
    /// complete immediately — so this is the whole of its on-screen time
    /// before the fade.
    private let reducedMotionHold: TimeInterval = 0.7
    private let words = ["Listen", "here"]
    /// Each line's own ink, overlapped so the pair still finishes in `inkDuration`.
    private var lineDuration: TimeInterval { inkDuration * 0.58 }

    var body: some View {
        ZStack {
            // Matches the `LaunchBackground` colour set, so launch hands off seamlessly.
            Color.appBackground
                .ignoresSafeArea()

            // `SignatureText` draws one line, so each word is its own; no outer
            // frame, so both keep their natural size rather than fitting a width.
            VStack(spacing: 0) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    SignatureText(
                        word,
                        isRevealed: isRevealed,
                        color: .appPrimaryText,
                        fontSize: 56,
                        duration: lineDuration,
                        delay: Double(index) * (inkDuration - lineDuration))
                }
            }
            .padding(.horizontal, 28)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(words.joined(separator: " "))
            .accessibilityAddTraits(.isHeader)
        }
        .opacity(opacity)
        // Deliberately no `.preferredColorScheme`, unlike About's own use of
        // its surface. Every colour here is a fixed value rather than a
        // semantic one, so the splash looks identical either way — and
        // forcing a scheme would hand the *window* a scheme change at the
        // exact moment the splash is clearing, which is the one moment that
        // has to look seamless.
        .task {
            if reduceMotion {
                try? await Task.sleep(for: .seconds(reducedMotionHold))
            } else {
                // One beat before the ink starts, so the reveal is seen
                // beginning rather than already underway on the first
                // rendered frame — the same settle About's entrance uses.
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                isRevealed = true
                try? await Task.sleep(for: .seconds(inkDuration + holdAfterInk))
            }
            guard !Task.isCancelled else { return }
            // A cross-fade stays appropriate under Reduce Motion — it is the
            // substitute for motion, not an instance of it.
            withAnimation(.easeInOut(duration: fadeDuration)) { opacity = 0 }
            try? await Task.sleep(for: .seconds(fadeDuration))
            guard !Task.isCancelled else { return }
            onFinished()
        }
    }
}

#Preview {
    SplashView(onFinished: {})
}
