import SwiftUI

struct CustomCard<Content: View>: View {
    var padding: EdgeInsets? = nil
    var onTap: (() -> Void)? = nil
    var color: Color? = nil
    var borderRadius: CGFloat = 16
    @ViewBuilder let content: () -> Content

    var body: some View {
        GlassSurface(
            padding: padding ?? EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
            width: .infinity,
            borderRadius: .circular(borderRadius),
            fill: color,
            alignment: .leading,
            onTap: onTap
        ) {
            content()
        }
    }
}

struct FDivider: View {
    @Environment(\.colorScheme) private var colorScheme
    var height: CGFloat = 16
    var thickness: CGFloat = 1
    var indent: CGFloat = 0
    var endIndent: CGFloat = 0
    var color: Color? = nil

    var body: some View {
        Rectangle()
            .fill(color ?? MaterialScheme.of(colorScheme).divider)
            .frame(height: thickness)
            .padding(.leading, indent)
            .padding(.trailing, endIndent)
            .frame(height: max(height, thickness))
    }
}

struct FVerticalDivider: View {
    @Environment(\.colorScheme) private var colorScheme
    var width: CGFloat = 16
    var thickness: CGFloat = 1
    var color: Color? = nil

    var body: some View {
        Rectangle()
            .fill(color ?? MaterialScheme.of(colorScheme).divider)
            .frame(width: thickness)
            .frame(width: max(width, thickness))
    }
}

struct BoxShadow {
    var color: Color
    var blurRadius: CGFloat = 0
    var spreadRadius: CGFloat = 0
    var offset: CGSize = .zero

    init(color: Color, blurRadius: CGFloat = 0, spreadRadius: CGFloat = 0, offset: CGSize = .zero) {
        self.color = color
        self.blurRadius = blurRadius
        self.spreadRadius = spreadRadius
        self.offset = offset
    }
}

func flutterShadowRadius(_ blurRadius: CGFloat) -> CGFloat {
    blurRadius > 0 ? blurRadius * 0.57735 + 0.5 : 0
}

extension View {
    func boxShadow(_ shadows: [BoxShadow]) -> some View {
        var view = AnyView(self)
        for shadow in shadows.reversed() {
            view = AnyView(view.shadow(color: shadow.color, radius: flutterShadowRadius(shadow.blurRadius), x: shadow.offset.width, y: shadow.offset.height))
        }
        return view
    }

    func boxShadow(_ shadow: BoxShadow) -> some View {
        self.shadow(color: shadow.color, radius: flutterShadowRadius(shadow.blurRadius), x: shadow.offset.width, y: shadow.offset.height)
    }

    func boxShadow(color: Color, blurRadius: CGFloat, offset: CGSize = .zero) -> some View {
        self.shadow(color: color, radius: flutterShadowRadius(blurRadius), x: offset.width, y: offset.height)
    }
}

extension CGSize {
    static func offset(_ dx: CGFloat, _ dy: CGFloat) -> CGSize { CGSize(width: dx, height: dy) }
}

extension EdgeInsets {
    static func all(_ v: CGFloat) -> EdgeInsets { EdgeInsets(top: v, leading: v, bottom: v, trailing: v) }
    static func symmetric(horizontal: CGFloat = 0, vertical: CGFloat = 0) -> EdgeInsets {
        EdgeInsets(top: vertical, leading: horizontal, bottom: vertical, trailing: horizontal)
    }
    static func only(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) -> EdgeInsets {
        EdgeInsets(top: top, leading: left, bottom: bottom, trailing: right)
    }
    static func fromLTRB(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> EdgeInsets {
        EdgeInsets(top: t, leading: l, bottom: b, trailing: r)
    }
    static let zero = EdgeInsets()
}

extension View {
    func padding(_ insets: EdgeInsets?) -> some View {
        padding(insets ?? EdgeInsets())
    }
}

struct OuterShadow<S: Shape>: View {
    let shape: S
    let shadows: [BoxShadow]

    var body: some View {
        shape
            .fill(Color.black)
            .boxShadow(shadows)
            .mask(
                Rectangle()
                    .padding(-200)
                    .overlay(shape.fill(Color.black).blendMode(.destinationOut))
                    .compositingGroup()
            )
            .allowsHitTesting(false)
    }
}

struct ShadowLayers<S: Shape>: View {
    let shape: S
    let shadows: [BoxShadow]

    var body: some View {
        ZStack {
            ForEach(Array(shadows.enumerated()), id: \.offset) { _, shadow in
                shape
                    .fill(shadow.color)
                    .padding(-shadow.spreadRadius)
                    .offset(shadow.offset)
                    .blur(radius: flutterShadowRadius(shadow.blurRadius))
            }
        }
        .allowsHitTesting(false)
    }
}

extension View {
    func shadowLayers<S: Shape>(_ shape: S, _ shadows: [BoxShadow]) -> some View {
        background(ShadowLayers(shape: shape, shadows: shadows))
    }
}
