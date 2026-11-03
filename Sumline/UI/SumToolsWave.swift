import SwiftUI

/// The "metal" wave over lines a SumTools change just touched. With Reduce Motion it becomes a terracotta glow
/// that fades out, without movement.
struct SumToolsWave: View {
    static let duration = 0.9
    let start: Date
    @AppStorage(SumlineSettings.sumToolsEffectKey) private var effect = "terracotta"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation) { context in
            let progress = min(1, context.date.timeIntervalSince(start) / Self.duration)
            if reduceMotion {
                Rectangle().fill(SumlineAppearance.accent.opacity(0.28 * (1 - progress)))
            } else {
                Rectangle()
                    .fill(.white)
                    .visualEffect { content, proxy in
                        content.colorEffect(ShaderLibrary.sumToolsWave(
                            .float2(proxy.size),
                            .float(progress),
                            .color(SumlineAppearance.accent),
                            .color(Color(red: 0.96, green: 0.86, blue: 0.74)),
                            .float(effect == "multicolor" ? 1 : 0)
                        ))
                    }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
