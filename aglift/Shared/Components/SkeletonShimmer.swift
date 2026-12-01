import SwiftUI

private struct ShimmerPhaseKey: EnvironmentKey {
    static let defaultValue: Double? = nil
}

extension EnvironmentValues {
    var shimmerPhase: Double? {
        get { self[ShimmerPhaseKey.self] }
        set { self[ShimmerPhaseKey.self] = newValue }
    }
}

struct SkeletonShimmer<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        TimelineView(.animation) { context in
            let ms = context.date.timeIntervalSinceReferenceDate * 1000
            let t = ms.truncatingRemainder(dividingBy: 1400) / 1400
            content().environment(\.shimmerPhase, t)
        }
    }
}

struct ShimmerGradient: View {
    let t: Double
    let colors: [Color]

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let beginX = (-3 + t * 6)
            let endX = (-1 + t * 6)
            LinearGradient(
                stops: [
                    .init(color: colors[0], location: 0),
                    .init(color: colors[1], location: 0.5),
                    .init(color: colors[2], location: 1),
                ],
                startPoint: UnitPoint(x: (beginX + 1) / 2, y: 0.5),
                endPoint: UnitPoint(x: (endX + 1) / 2, y: 0.5)
            )
            .frame(width: w)
        }
    }
}

struct SkeletonBone: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.shimmerPhase) private var phase
    let height: CGFloat
    var width: CGFloat? = nil
    var radius: CGFloat = 6

    var body: some View {
        let isDark = colorScheme == .dark
        let colors: [Color] = isDark
            ? [Color.white.withValues(alpha: 0.06), Color.white.withValues(alpha: 0.12), Color.white.withValues(alpha: 0.06)]
            : [Color(hex: 0xFFDFDFEC), Color(hex: 0xFFF2F2FA), Color(hex: 0xFFDFDFEC)]
        Group {
            if let phase {
                ShimmerGradient(t: phase, colors: colors)
            } else {
                isDark ? Color.white.withValues(alpha: 0.08) : Color(hex: 0xFFDFDFEC)
            }
        }
        .frame(width: width, height: height)
        .frame(maxWidth: width == nil ? .infinity : nil)
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}
