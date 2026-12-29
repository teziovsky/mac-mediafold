import SwiftUI

/// A small ring that fills clockwise from the top.
struct ProgressRing: View {
    let fraction: Double
    var size: CGFloat = 18

    private var lineWidth: CGFloat { size * 0.15 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.off, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(Palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
        .animation(.smooth(duration: 0.3), value: fraction)
        .accessibilityHidden(true)
    }
}
