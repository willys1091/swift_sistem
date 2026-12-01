import SwiftUI

struct BorderRadius: Equatable {
    var topLeading: CGFloat
    var topTrailing: CGFloat
    var bottomLeading: CGFloat
    var bottomTrailing: CGFloat

    static func circular(_ r: CGFloat) -> BorderRadius {
        BorderRadius(topLeading: r, topTrailing: r, bottomLeading: r, bottomTrailing: r)
    }

    static func vertical(top: CGFloat = 0, bottom: CGFloat = 0) -> BorderRadius {
        BorderRadius(topLeading: top, topTrailing: top, bottomLeading: bottom, bottomTrailing: bottom)
    }

    static let zero = BorderRadius.circular(0)

    var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: topLeading,
            bottomLeadingRadius: bottomLeading,
            bottomTrailingRadius: bottomTrailing,
            topTrailingRadius: topTrailing,
            style: .circular
        )
    }

    func deflated(_ d: CGFloat) -> BorderRadius {
        BorderRadius(
            topLeading: max(0, topLeading - d),
            topTrailing: max(0, topTrailing - d),
            bottomLeading: max(0, bottomLeading - d),
            bottomTrailing: max(0, bottomTrailing - d)
        )
    }

    func path(in rect: CGRect) -> Path {
        shape.path(in: rect)
    }
}

struct GlassSurface<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var padding: EdgeInsets?
    var margin: EdgeInsets?
    var width: CGFloat?
    var height: CGFloat?
    var borderRadius: BorderRadius
    var fill: Color?
    var tint: Color?
    var outline: Color?
    var blur: CGFloat
    var elevated: Bool
    var clip: Bool
    var alignment: Alignment
    var onTap: (() -> Void)?
    var onLongPress: (() -> Void)?
    @ViewBuilder let content: () -> Content

    init(
        padding: EdgeInsets? = nil,
        margin: EdgeInsets? = nil,
        width: CGFloat? = nil,
        height: CGFloat? = nil,
        borderRadius: BorderRadius = .circular(16),
        fill: Color? = nil,
        tint: Color? = nil,
        outline: Color? = nil,
        blur: CGFloat = 0,
        elevated: Bool = true,
        clip: Bool = true,
        alignment: Alignment = .topLeading,
        onTap: (() -> Void)? = nil,
        onLongPress: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.margin = margin
        self.width = width
        self.height = height
        self.borderRadius = borderRadius
        self.fill = fill
        self.tint = tint
        self.outline = outline
        self.blur = blur
        self.elevated = elevated
        self.clip = clip
        self.alignment = alignment
        self.onTap = onTap
        self.onLongPress = onLongPress
        self.content = content
    }

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        let shape = borderRadius.shape
        let fixedWidth: CGFloat? = (width?.isFinite ?? false) ? width : nil
        let sized = content()
            .padding(padding ?? .zero)
            .frame(width: fixedWidth, height: height, alignment: alignment)
            .frame(maxWidth: width == .infinity ? .infinity : nil, alignment: alignment)
        Group {
            if onTap != nil || onLongPress != nil {
                InkWell(radius: borderRadius.topLeading, onTap: onTap, onLongPress: onLongPress) { sized }
            } else {
                sized
            }
        }
        .modifier(GlassClip(shape: shape, enabled: clip))
        .background(GlassPaint(glass: glass, borderRadius: borderRadius, fill: fill ?? glass.fill, tint: tint))
        .background {
            if blur > 0 {
                BlurView(style: glass.isDark ? .dark : .systemUltraThinMaterialLight)
                    .clipShape(shape)
            }
        }
        .background {
            if elevated {
                OutsideShadows(borderRadius: borderRadius, shadows: glass.shadows)
            }
        }
        .overlay(GlassRim(glass: glass, borderRadius: borderRadius, outline: outline))
        .padding(margin ?? .zero)
    }
}

private struct GlassClip: ViewModifier {
    let shape: UnevenRoundedRectangle
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.clipShape(shape)
        } else {
            content
        }
    }
}

func cssLinearGradient(_ rect: CGRect, _ degrees: Double, _ colors: [Color], stops: [CGFloat]? = nil, stopsPx: [CGFloat]? = nil) -> GraphicsContext.Shading {
    let rad = degrees * .pi / 180
    let dx = CGFloat(sin(rad))
    let dy = CGFloat(-cos(rad))
    let length = rect.width * abs(CGFloat(sin(rad))) + rect.height * abs(CGFloat(cos(rad)))
    let half = length / 2
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let start = CGPoint(x: center.x - dx * half, y: center.y - dy * half)
    let end = CGPoint(x: center.x + dx * half, y: center.y + dy * half)
    let resolved: [CGFloat]
    if let stopsPx {
        resolved = stopsPx.map { length <= 0 ? 1 : min(1, max(0, $0 / length)) }
    } else if let stops {
        resolved = stops
    } else {
        resolved = colors.indices.map { colors.count > 1 ? CGFloat($0) / CGFloat(colors.count - 1) : 0 }
    }
    let gradient = Gradient(stops: zip(colors, resolved).map { Gradient.Stop(color: $0, location: $1) })
    return .linearGradient(gradient, startPoint: start, endPoint: end)
}

struct OutsideShadows: View {
    let borderRadius: BorderRadius
    let shadows: [BoxShadow]

    var body: some View {
        let shape = borderRadius.shape
        ZStack {
            ForEach(Array(shadows.enumerated()), id: \.offset) { _, s in
                shape
                    .inset(by: -s.spreadRadius)
                    .fill(s.color)
                    .offset(s.offset)
                    .blur(radius: flutterShadowRadius(s.blurRadius))
            }
        }
        .mask(
            Rectangle()
                .padding(-160)
                .overlay(shape.fill(Color.black).blendMode(.destinationOut))
                .compositingGroup()
        )
        .allowsHitTesting(false)
    }
}

struct GlassPaint: View {
    let glass: AppGlass
    let borderRadius: BorderRadius
    let fill: Color
    var tint: Color? = nil

    var body: some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            let rect = CGRect(origin: .zero, size: size)
            let path = borderRadius.path(in: rect)
            ctx.fill(path, with: .color(fill))
            if let tint { ctx.fill(path, with: .color(tint)) }
            ctx.clip(to: path)
            ctx.fill(Path(rect), with: cssLinearGradient(rect, glass.sheenAngle, glass.sheenColors, stopsPx: glass.sheenStops))
            let edge = min(24, size.height / 2)
            if glass.glowTop.alphaValue > 0 {
                ctx.fill(
                    Path(CGRect(x: 0, y: 0, width: size.width, height: edge)),
                    with: .linearGradient(Gradient(colors: [glass.glowTop, glass.glowTop.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: edge))
                )
            }
            if glass.shadeBottom.alphaValue > 0 {
                ctx.fill(
                    Path(CGRect(x: 0, y: size.height - edge, width: size.width, height: edge)),
                    with: .linearGradient(Gradient(colors: [glass.shadeBottom.opacity(0), glass.shadeBottom]), startPoint: CGPoint(x: 0, y: size.height - edge), endPoint: CGPoint(x: 0, y: size.height))
                )
            }
            var bevel = Path()
            bevel.addPath(path)
            bevel.addPath(borderRadius.path(in: rect.offsetBy(dx: 0, dy: glass.bevelWidth)))
            ctx.fill(bevel, with: .color(glass.bevel), style: FillStyle(eoFill: true))
        }
        .allowsHitTesting(false)
    }
}

struct GlassRim: View {
    let glass: AppGlass
    let borderRadius: BorderRadius
    var outline: Color? = nil

    var body: some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            let rect = CGRect(origin: .zero, size: size)
            let path = borderRadius.deflated(0.5).path(in: rect.insetBy(dx: 0.5, dy: 0.5))
            if let outline {
                ctx.stroke(path, with: .color(outline), lineWidth: 1)
            } else {
                ctx.stroke(path, with: cssLinearGradient(rect, glass.rimAngle, glass.rimColors, stops: glass.rimStops), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}

struct GlassBarBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var color: Color? = nil
    var hairline = true
    var shadow = true

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        ZStack(alignment: .bottom) {
            BlurView(style: glass.isDark ? .dark : .light)
            Rectangle().fill(color ?? glass.bar)
            if hairline {
                Rectangle().fill(glass.sep).frame(height: 1)
            }
        }
        .clipped()
        .background {
            if shadow {
                OutsideShadows(borderRadius: .zero, shadows: glass.barShadows)
            }
        }
    }
}
