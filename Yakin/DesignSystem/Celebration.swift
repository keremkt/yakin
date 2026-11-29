import SwiftUI
import YakinUI

/// Confetti burst for big moments (partner joined). Plain fade with Reduce Motion (CLAUDE.md §5.3).
struct Celebration: View {
    var trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let pieces: [(x: CGFloat, color: Color, size: CGFloat, delay: Double)] = (0..<28).map { index in
        let colors = [YakinColor.accent, YakinColor.accentSoft, Color(hex: 0xFFF0B8), Color(hex: 0xD9E8CB), Color(hex: 0xCFE3F5)]
        return (
            x: CGFloat((index * 37) % 100) / 100,
            color: colors[index % colors.count],
            size: CGFloat(6 + (index * 7) % 8),
            delay: Double(index % 7) * 0.05
        )
    }

    var body: some View {
        GeometryReader { proxy in
            if reduceMotion {
                Color.clear
            } else {
                ForEach(Self.pieces.indices, id: \.self) { index in
                    let piece = Self.pieces[index]
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(piece.color)
                        .frame(width: piece.size, height: piece.size * 1.6)
                        .phaseAnimator([0.0, 1.0], trigger: trigger) { content, phase in
                            content
                                .rotationEffect(.degrees(phase * 540))
                                .offset(
                                    x: piece.x * proxy.size.width,
                                    y: phase * (proxy.size.height + 40) - 40
                                )
                                .opacity(1 - phase * 0.8)
                        } animation: { phase in
                            phase == 1 ? .easeIn(duration: 1.6).delay(piece.delay) : .linear(duration: 0)
                        }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
