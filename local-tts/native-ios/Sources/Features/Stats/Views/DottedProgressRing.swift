import SwiftUI

/// Small dotted progress ring; My Shelf's Stats button shows today's goal with it.
struct DottedProgressRing: View {
    /// 0...1, clamped here since nothing else validates it.
    let progress: Double
    var diameter: CGFloat = 22
    var dotCount: Int = 16
    /// Centre spacing as a multiple of dot width; dot size derives from it so dots never touch.
    var gapRatio: CGFloat = 1.5
    var litColor: Color = .tabSelected
    var unlitColor: Color = BookShelfPalette.primaryText.opacity(0.22)

    private var clamped: Double { min(max(progress, 0), 1) }
    private var litDotCount: Int { Int((Double(dotCount) * clamped).rounded()) }

    private var dotSpacing: CGFloat { .pi * diameter / CGFloat(dotCount) }
    private var dotDiameter: CGFloat { dotSpacing / max(gapRatio, 1) }
    private var ringRadius: CGFloat { (diameter - dotDiameter) / 2 }

    var body: some View {
        ZStack {
            ForEach(0..<dotCount, id: \.self) { index in
                Circle()
                    .fill(index < litDotCount ? litColor : unlitColor)
                    .frame(width: dotDiameter, height: dotDiameter)
                    .offset(offset(at: index))
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }

    private func offset(at index: Int) -> CGSize {
        let angle = Angle.degrees(-90 + 360 * Double(index) / Double(dotCount))
        return CGSize(
            width: CGFloat(cos(angle.radians)) * ringRadius,
            height: CGFloat(sin(angle.radians)) * ringRadius)
    }
}

#Preview {
    HStack(spacing: 20) {
        DottedProgressRing(progress: 0)
        DottedProgressRing(progress: 0.4)
        DottedProgressRing(progress: 1)
    }
    .padding(30)
    .background(BookShelfPalette.background)
}
