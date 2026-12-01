import SwiftUI

protocol FlutterCurve: Sendable {
    func transform(_ t: Double) -> Double
}

struct CubicCurve: FlutterCurve {
    let a: Double
    let b: Double
    let c: Double
    let d: Double

    private func evaluate(_ p1: Double, _ p2: Double, _ m: Double) -> Double {
        3 * p1 * (1 - m) * (1 - m) * m + 3 * p2 * (1 - m) * m * m + m * m * m
    }

    func transform(_ t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }
        var start = 0.0
        var end = 1.0
        while true {
            let midpoint = (start + end) / 2
            let estimate = evaluate(a, c, midpoint)
            if abs(t - estimate) < 0.001 { return evaluate(b, d, midpoint) }
            if estimate < t { start = midpoint } else { end = midpoint }
        }
    }
}

struct ThreePointCubicCurve: FlutterCurve {
    let a1: CGPoint
    let b1: CGPoint
    let midpoint: CGPoint
    let a2: CGPoint
    let b2: CGPoint

    func transform(_ t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }
        let firstCurve = t < midpoint.x
        let scaleX = firstCurve ? midpoint.x : 1 - midpoint.x
        let scaleY = firstCurve ? midpoint.y : 1 - midpoint.y
        let scaledT = (t - (firstCurve ? 0 : midpoint.x)) / scaleX
        if firstCurve {
            return CubicCurve(a: a1.x / scaleX, b: a1.y / scaleY, c: b1.x / scaleX, d: b1.y / scaleY).transform(scaledT) * scaleY
        }
        return CubicCurve(
            a: (a2.x - midpoint.x) / scaleX,
            b: (a2.y - midpoint.y) / scaleY,
            c: (b2.x - midpoint.x) / scaleX,
            d: (b2.y - midpoint.y) / scaleY
        ).transform(scaledT) * scaleY + midpoint.y
    }
}

enum FlutterCurves {
    static let linearToEaseOut = CubicCurve(a: 0.35, b: 0.91, c: 0.33, d: 0.97)
    static let easeIn = CubicCurve(a: 0.42, b: 0, c: 1, d: 1)
    static let fastEaseInToSlowEaseOut = ThreePointCubicCurve(
        a1: CGPoint(x: 0.056, y: 0.024),
        b1: CGPoint(x: 0.108, y: 0.3085),
        midpoint: CGPoint(x: 0.198, y: 0.541),
        a2: CGPoint(x: 0.3655, y: 1.0),
        b2: CGPoint(x: 0.5465, y: 0.989)
    )
}

private var routeWidth: CGFloat {
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen.bounds.width }.first ?? 0
}

private struct CurvedSlide: GeometryEffect {
    var progress: CGFloat
    let from: CGFloat
    let to: CGFloat
    let curve: any FlutterCurve

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let c = CGFloat(curve.transform(Double(progress)))
        return ProjectionTransform(CGAffineTransform(translationX: from + (to - from) * c, y: 0))
    }
}

private struct CurvedOpacity: ViewModifier, Animatable {
    var progress: CGFloat
    let curve: any FlutterCurve
    let maxOpacity: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(Double(maxOpacity) * curve.transform(Double(progress)))
    }
}

private struct CupertinoIncoming: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        let progress: CGFloat = phase == .willAppear ? 0 : 1
        let width = routeWidth
        content
            .background(alignment: .leading) {
                LinearGradient(colors: [.clear, Color(hex: 0x04000000)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: width * 0.05)
                    .offset(x: -width * 0.05)
                    .modifier(CurvedOpacity(progress: progress, curve: FlutterCurves.linearToEaseOut, maxOpacity: 1))
                    .allowsHitTesting(false)
            }
            .modifier(CurvedSlide(progress: progress, from: width, to: 0, curve: FlutterCurves.fastEaseInToSlowEaseOut))
    }
}

private struct CupertinoOutgoing: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(CurvedSlide(progress: phase == .didDisappear ? 1 : 0, from: 0, to: -routeWidth / 3, curve: FlutterCurves.linearToEaseOut))
    }
}

private struct FadeIncoming: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(CurvedOpacity(progress: phase == .willAppear ? 0 : 1, curve: FlutterCurves.easeIn, maxOpacity: 1))
    }
}

private struct HoldOutgoing: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.opacity(phase == .didDisappear ? 0.999 : 1)
    }
}

enum RootTransition {
    case fade
    case splashReveal
    case cupertino

    var transition: AnyTransition {
        switch self {
        case .fade, .splashReveal:
            return .asymmetric(insertion: AnyTransition(FadeIncoming()), removal: AnyTransition(CupertinoOutgoing()))
        case .cupertino:
            return .asymmetric(insertion: AnyTransition(CupertinoIncoming()), removal: AnyTransition(CupertinoOutgoing()))
        }
    }

    static var splashTransition: AnyTransition {
        .asymmetric(insertion: .identity, removal: AnyTransition(HoldOutgoing()))
    }

    var duration: TimeInterval {
        switch self {
        case .fade: return 0.6
        case .splashReveal: return 0.2
        case .cupertino: return 0.5
        }
    }
}
