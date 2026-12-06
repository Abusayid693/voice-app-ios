import SwiftUI

/// Shared woven finish for shelf spines and decorative book covers.
struct BookClothTexture: View {
    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 0
            while y < size.height {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(.white.opacity(0.20)), lineWidth: 0.5)
                y += 2
            }

            var x: CGFloat = 0
            while x < size.width {
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(line, with: .color(.black.opacity(0.14)), lineWidth: 0.45)
                x += 2.5
            }

            var dotY: CGFloat = 1
            var row = 0
            while dotY < size.height {
                var dotX: CGFloat = row.isMultiple(of: 2) ? 1 : 2.5
                while dotX < size.width {
                    let dot = CGRect(x: dotX, y: dotY, width: 0.65, height: 0.65)
                    context.fill(Path(ellipseIn: dot), with: .color(.black.opacity(0.18)))
                    dotX += 4
                }
                dotY += 4
                row += 1
            }
        }
        .blendMode(.overlay)
        .opacity(0.72)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
