import SwiftUI

/// Reserves space for a face-centered ring without shrinking it into the head's blob.
struct HomeStartArtworkLayout {
    let size: CGSize
    static let exitTravel: CGFloat = 1.15

    var portraitHeight: CGFloat { min(size.height, size.width / 0.8) }
    var faceCenter: CGPoint {
        CGPoint(x: -portraitHeight * 0.8 * 0.01, y: -portraitHeight * 0.26)
    }
    var voiceCardSide: CGFloat { min(64, size.width * 0.18) * 0.9 }
    var voiceRadius: CGFloat {
        max(0, size.width / 2 - abs(faceCenter.x) - voiceCardSide / 2 - 6) * 0.82875
    }
}

/// One layer in the shared scene; the listener and blob remain mounted underneath.
struct HomeStartVoiceOrbit: View {
    let isActive: Bool
    let travel: CGFloat
    let center: CGPoint
    @State private var orbitStart = Date.now

    private let codes = [
        "af_heart", "am_adam", "am_fenrir", "af_bella",
        "af_nicole", "am_liam", "af_sarah", "bf_alice",
    ]

    var body: some View {
        GeometryReader { geometry in
            let layout = HomeStartArtworkLayout(size: geometry.size)
            let radius = layout.voiceRadius
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isActive)) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(orbitStart))
                let rotation = Angle.degrees(elapsed * 6)
                ZStack {
                    ForEach(Array(codes.enumerated()), id: \.element) { index, code in
                        portrait(code: code, side: layout.voiceCardSide)
                            .rotationEffect(-rotation)
                            .animation(nil, value: rotation)
                            .modifier(HomeStartOrbitItem(
                                travel: travel,
                                originY: 0,
                                destination: destination(index: index, radius: radius),
                                delay: Double(index) * 0.035,
                                hasMotion: isActive))
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                // Rotate the whole ring independently of the radial reveal/exit animation.
                .rotationEffect(rotation)
                .animation(nil, value: rotation)
                .offset(x: center.x, y: center.y)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func destination(index: Int, radius: CGFloat) -> CGSize {
        let base = Double(index) / Double(codes.count) * 2 * Double.pi
        let angle = base - Double.pi / 2 + Double.pi / 8
        return CGSize(
            width: CGFloat(cos(angle)) * radius,
            height: CGFloat(sin(angle)) * radius)
    }

    private func portrait(code: String, side: CGFloat) -> some View {
        Image(VoiceCoverArt.assetName(for: code))
            .resizable()
            .scaledToFill()
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: side * 0.22))
            .overlay {
                RoundedRectangle(cornerRadius: side * 0.22)
                    .strokeBorder(Color.appPrimaryText.opacity(0.12), lineWidth: 0.5)
            }
    }
}

/// Radial reveal/exit shared by books and voices, with each composition's own center.
struct HomeStartOrbitItem: ViewModifier {
    let travel: CGFloat
    let originY: CGFloat
    let destination: CGSize
    let delay: Double
    let hasMotion: Bool
    var originX: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .scaleEffect(travel == 0 ? 0.25 : 1)
            .offset(
                x: originX + (destination.width - originX) * travel,
                y: originY + (destination.height - originY) * travel)
            .animation(
                hasMotion ? .easeInOut(duration: travel == 1 ? 1 : 0.6).delay(delay) : nil,
                value: travel)
            .opacity(travel == 1 ? 1 : 0)
            .animation(
                hasMotion ? .easeInOut(duration: 0.35)
                    .delay(travel == 1 ? 0.45 + delay : delay) : nil,
                value: travel)
    }
}
