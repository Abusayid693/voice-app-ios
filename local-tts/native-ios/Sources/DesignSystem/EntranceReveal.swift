import SwiftUI

/// Staggered fade-and-rise entrance shared by About and Stats. Shown at once
/// under Reduce Motion; hidden content takes no taps and is hidden from VoiceOver.
private struct EntranceReveal: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isVisible: Bool
    let delay: TimeInterval

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || isVisible ? 1 : 0)
            .offset(y: reduceMotion || isVisible ? 0 : 14)
            .animation(
                isVisible && !reduceMotion
                    ? .easeOut(duration: 0.44).delay(delay)
                    : nil,
                value: isVisible)
            .allowsHitTesting(reduceMotion || isVisible)
            .accessibilityHidden(!reduceMotion && !isVisible)
    }
}

extension View {
    func entranceReveal(isVisible: Bool, delay: TimeInterval) -> some View {
        modifier(EntranceReveal(isVisible: isVisible, delay: delay))
    }
}
