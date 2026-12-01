import SwiftUI

enum MaterialCurves {
    static func cubic(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }
        func evaluate(_ p1: Double, _ p2: Double, _ m: Double) -> Double {
            3 * p1 * (1 - m) * (1 - m) * m + 3 * p2 * (1 - m) * m * m + m * m * m
        }
        var start = 0.0
        var end = 1.0
        while true {
            let midpoint = (start + end) / 2
            let estimate = evaluate(a, c, midpoint)
            if abs(t - estimate) < 0.001 {
                return evaluate(b, d, midpoint)
            }
            if estimate < t { start = midpoint } else { end = midpoint }
        }
    }

    static func fastOutSlowIn(_ t: Double) -> Double { cubic(0.4, 0.0, 0.2, 1.0, t) }
    static func easeOutCubic(_ t: Double) -> Double { cubic(0.215, 0.61, 0.355, 1.0, t) }
    static func easeInOut(_ t: Double) -> Double { cubic(0.42, 0.0, 0.58, 1.0, t) }
    static func easeOut(_ t: Double) -> Double { cubic(0.0, 0.0, 0.58, 1.0, t) }
    static func easeIn(_ t: Double) -> Double { cubic(0.42, 0.0, 1.0, 1.0, t) }

    static func interval(_ begin: Double, _ end: Double, _ t: Double, _ curve: (Double) -> Double = { $0 }) -> Double {
        let v = ((t - begin) / (end - begin)).clamp(0, 1)
        return v == 0 || v == 1 ? v : curve(v)
    }
}

extension Animation {
    static let fastOutSlowIn = Animation.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.3)

    static func easeOutCubic(_ duration: Double) -> Animation { .timingCurve(0.215, 0.61, 0.355, 1.0, duration: duration) }
    static func easeInOutCubic(_ duration: Double) -> Animation { .timingCurve(0.645, 0.045, 0.355, 1.0, duration: duration) }
    static func easeOutQuint(_ duration: Double) -> Animation { .timingCurve(0.23, 1.0, 0.32, 1.0, duration: duration) }
    static func easeOutBack(_ duration: Double) -> Animation { .timingCurve(0.175, 0.885, 0.32, 1.275, duration: duration) }
    static func easeInOutSine(_ duration: Double) -> Animation { .timingCurve(0.445, 0.05, 0.55, 0.95, duration: duration) }
    static func flutterEaseOut(_ duration: Double) -> Animation { .timingCurve(0.0, 0.0, 0.58, 1.0, duration: duration) }
    static func flutterEaseIn(_ duration: Double) -> Animation { .timingCurve(0.42, 0.0, 1.0, 1.0, duration: duration) }
    static func flutterEaseInOut(_ duration: Double) -> Animation { .timingCurve(0.42, 0.0, 0.58, 1.0, duration: duration) }
    static func flutterEase(_ duration: Double) -> Animation { .timingCurve(0.25, 0.1, 0.25, 1.0, duration: duration) }
}

struct CircularProgressIndicator: View {
    @Environment(\.colorScheme) private var colorScheme
    var value: Double? = nil
    var color: Color? = nil
    var backgroundColor: Color? = nil
    var strokeWidth: CGFloat = 4
    var size: CGFloat? = nil

    var body: some View {
        let indicator = color ?? MaterialScheme.of(colorScheme).primary
        Group {
            if let value {
                ZStack {
                    if let backgroundColor {
                        Circle().stroke(backgroundColor, lineWidth: strokeWidth)
                    }
                    Circle()
                        .trim(from: 0, to: value.clamp(0, 1))
                        .stroke(indicator, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
                .padding(strokeWidth / 2)
            } else {
                TimelineView(.animation) { context in
                    let ms = context.date.timeIntervalSinceReferenceDate * 1000
                    let period = 1333.0
                    let t = ms.truncatingRemainder(dividingBy: period) / period
                    let rotation = ms.truncatingRemainder(dividingBy: period * 5) / (period * 5)
                    let head = MaterialCurves.interval(0, 0.5, t, MaterialCurves.fastOutSlowIn)
                    let tail = MaterialCurves.interval(0.5, 1, t, MaterialCurves.fastOutSlowIn)
                    let startAngle = -Double.pi / 2 + tail * 1.5 * .pi + rotation * 2 * .pi + t * 0.5 * .pi
                    let sweep = max(head * 1.5 * .pi - tail * 1.5 * .pi, 0.001)
                    Canvas { ctx, canvasSize in
                        let rect = CGRect(origin: .zero, size: canvasSize).insetBy(dx: strokeWidth / 2, dy: strokeWidth / 2)
                        if let backgroundColor {
                            ctx.stroke(Path(ellipseIn: rect), with: .color(backgroundColor), lineWidth: strokeWidth)
                        }
                        var path = Path()
                        path.addArc(
                            center: CGPoint(x: rect.midX, y: rect.midY),
                            radius: rect.width / 2,
                            startAngle: .radians(startAngle),
                            endAngle: .radians(startAngle + sweep),
                            clockwise: false
                        )
                        ctx.stroke(path, with: .color(indicator), style: StrokeStyle(lineWidth: strokeWidth, lineCap: .square))
                    }
                }
            }
        }
        .frame(width: size ?? 36, height: size ?? 36)
    }
}

struct LinearProgressIndicator: View {
    @Environment(\.colorScheme) private var colorScheme
    var value: Double? = nil
    var color: Color? = nil
    var backgroundColor: Color? = nil
    var minHeight: CGFloat = 4
    var borderRadius: CGFloat = 0

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(backgroundColor ?? scheme.secondaryContainer)
                if let value {
                    Rectangle()
                        .fill(color ?? scheme.primary)
                        .frame(width: proxy.size.width * value.clamp(0, 1))
                } else {
                    TimelineView(.animation) { context in
                        let ms = context.date.timeIntervalSinceReferenceDate * 1000
                        let t = ms.truncatingRemainder(dividingBy: 1800) / 1800
                        let x1 = MaterialCurves.interval(0.2, 0.733, t, { MaterialCurves.cubic(0.5, 0, 0.7, 0.98, $0) }) * 2.6 - 1.0
                        let x2 = MaterialCurves.interval(0, 0.6, t, { MaterialCurves.cubic(0.2, 0, 0.8, 1, $0) }) * 2.5 - 0.6
                        let w = proxy.size.width
                        ZStack(alignment: .leading) {
                            Rectangle().fill(color ?? scheme.primary)
                                .frame(width: max(0, w * 0.6), height: minHeight)
                                .offset(x: w * x2)
                            Rectangle().fill(color ?? scheme.primary)
                                .frame(width: max(0, w * 0.4), height: minHeight)
                                .offset(x: w * x1)
                        }
                    }
                }
            }
        }
        .frame(height: minHeight)
        .clipShape(RoundedRectangle(cornerRadius: borderRadius))
    }
}
