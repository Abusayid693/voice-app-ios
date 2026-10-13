import SwiftUI

/// A two-sided flap; rapid value changes finish the current turn, then show the latest value.
struct FlipClockTile: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Int
    let fontSize: CGFloat
    let surfaceColor: Color

    @State private var displayedValue: Int
    @State private var requestedValue: Int
    @State private var turn: Turn?
    @State private var isVisible = false

    init(value: Int, fontSize: CGFloat, surfaceColor: Color) {
        self.value = value
        self.fontSize = fontSize
        self.surfaceColor = surfaceColor
        _displayedValue = State(initialValue: value)
        _requestedValue = State(initialValue: value)
    }

    var body: some View {
        ZStack {
            if let turn {
                FlipClockTurn(
                    from: turn.from, to: turn.to,
                    fontSize: fontSize, surfaceColor: surfaceColor,
                    onComplete: { finish(turn) })
                    .id(turn.id)
            } else {
                FlipClockFace(
                    from: displayedValue, to: displayedValue,
                    progress: 1, fontSize: fontSize, surfaceColor: surfaceColor)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value.formatted())
        .onAppear {
            isVisible = true
            settle(on: value)
        }
        .onChange(of: value) { _, newValue in
            requestedValue = newValue
            if reduceMotion || !isVisible {
                settle(on: newValue)
            } else if turn == nil, displayedValue != newValue {
                turn = Turn(from: displayedValue, to: newValue)
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced { settle(on: value) }
        }
        .onDisappear {
            isVisible = false
            settle(on: value)
        }
    }

    private func finish(_ completed: Turn) {
        guard isVisible, turn?.id == completed.id else { return }
        displayedValue = completed.to
        turn = requestedValue == displayedValue
            ? nil : Turn(from: displayedValue, to: requestedValue)
    }

    private func settle(on value: Int) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            turn = nil
            displayedValue = value
            requestedValue = value
        }
    }

    private struct Turn: Identifiable {
        let id = UUID()
        let from: Int
        let to: Int
    }
}

private struct FlipClockTurn: View {
    let from: Int
    let to: Int
    let fontSize: CGFloat
    let surfaceColor: Color
    let onComplete: () -> Void
    @State private var progress: Double = 0

    var body: some View {
        FlipClockFace(
            from: from, to: to, progress: progress,
            fontSize: fontSize, surfaceColor: surfaceColor)
            .task {
                // Mount each new flap at its starting angle before turning it.
                await Task.yield()
                guard !Task.isCancelled else { return }
                withAnimation(.linear(duration: 0.64), completionCriteria: .removed) {
                    progress = 1
                } completion: {
                    onComplete()
                }
            }
    }
}

/// Only this small surface interpolates per frame; the Stats page does not tick.
private struct FlipClockFace: View, Animatable {
    let from: Int
    let to: Int
    var progress: Double
    let fontSize: CGFloat
    let surfaceColor: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let p = min(max(progress, 0), 1)
            let falling = min(p / 0.46, 1)
            let landing = max((p - 0.46) / 0.54, 0)

            ZStack(alignment: .top) {
                half(value: to, top: true, size: size, shade: 0.28 * (1 - falling))

                half(value: from, top: false, size: size, shade: p < 0.46 ? 0.20 * falling : 0)
                    .offset(y: size.height / 2)

                if p < 0.46 {
                    half(value: from, top: true, size: size, shade: 0.30 * falling)
                        .compositingGroup()
                        .rotation3DEffect(
                            .degrees(-90 * falling * falling),
                            axis: (x: 1, y: 0, z: 0), anchor: .bottom,
                            perspective: 0.35)
                        .shadow(color: .black.opacity(0.28 * falling), radius: 3, y: 3)
                } else {
                    half(value: to, top: false, size: size, shade: 0.32 * (1 - landing))
                        .compositingGroup()
                        .rotation3DEffect(
                            .degrees(landingAngle(landing)),
                            axis: (x: 1, y: 0, z: 0), anchor: .top,
                            perspective: 0.35)
                        .shadow(color: .black.opacity(0.24 * (1 - landing)), radius: 3, y: 3)
                        .offset(y: size.height / 2)
                }

                Rectangle()
                    .fill(.black.opacity(0.85))
                    .frame(height: 1.5)
                    .overlay(alignment: .bottom) {
                        Color.white.opacity(0.09).frame(height: 0.5)
                    }
                    .offset(y: size.height / 2 - 0.75)

                HStack {
                    hinge
                    Spacer()
                    hinge
                }
                .padding(.horizontal, 3)
                .offset(y: size.height / 2 - 4)
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .background(surfaceColor, in: RoundedRectangle(cornerRadius: 20))
        }
    }

    private var hinge: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(Color.black.opacity(0.75))
            .overlay {
                RoundedRectangle(cornerRadius: 1).strokeBorder(.white.opacity(0.10), lineWidth: 0.5)
            }
            .frame(width: 3, height: 8)
    }

    private func half(value: Int, top: Bool, size: CGSize, shade: Double) -> some View {
        // Both halves crop the same full-size face so the glyph baseline never shifts.
        ZStack {
            surfaceColor
                .overlay {
                    LinearGradient(
                        colors: [.white.opacity(0.035), .black.opacity(0.06)],
                        startPoint: .top, endPoint: .bottom)
                }
            Text(String(format: "%02d", value))
                .font(.system(size: fontSize, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(12)
        }
        .frame(width: size.width, height: size.height)
        .overlay(Color.black.opacity(shade))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .frame(height: size.height / 2, alignment: top ? .top : .bottom)
        .clipped()
    }

    private func landingAngle(_ progress: Double) -> Double {
        if progress < 0.82 {
            let t = progress / 0.82
            return 90 * pow(1 - t, 3)
        }
        // A small overshoot makes the lower leaf feel like it hits a physical stop.
        return -2.5 * sin((progress - 0.82) / 0.18 * .pi)
    }
}

#Preview("Mechanical flip") {
    @Previewable @State var value = 5
    VStack(spacing: 24) {
        FlipClockTile(value: value, fontSize: 58, surfaceColor: .appBackground)
            .frame(width: 174, height: 174)
        HStack {
            Button("Back") { value = max(value - 1, 0) }
            Button("Next") { value += 1 }
            Button("Jump") { value = value == 59 ? 0 : 59 }
        }
    }
    .padding(30)
    .background(BookShelfPalette.background)
}
