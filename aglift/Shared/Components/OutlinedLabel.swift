import SwiftUI

struct OutlineGapBorder: Shape {
    var radius: CGFloat
    var lineWidth: CGFloat
    var gapStart: CGFloat
    var gapExtent: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(gapStart, gapExtent) }
        set {
            gapStart = newValue.first
            gapExtent = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        let radius = max(0, min(self.radius - lineWidth / 2, min(r.width, r.height) / 2))
        guard gapExtent > 0.01 else {
            return Path(roundedRect: r, cornerRadius: radius)
        }
        let start = max(r.minX + radius, r.minX + max(0, gapStart))
        let end = min(r.maxX - radius, start + gapExtent)
        var path = Path()
        path.move(to: CGPoint(x: end, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
        path.addArc(center: CGPoint(x: r.maxX - radius, y: r.minY + radius), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        path.addArc(center: CGPoint(x: r.maxX - radius, y: r.maxY - radius), radius: radius, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        path.addArc(center: CGPoint(x: r.minX + radius, y: r.maxY - radius), radius: radius, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + radius))
        path.addArc(center: CGPoint(x: r.minX + radius, y: r.minY + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: start, y: r.minY))
        return path
    }
}

struct OutlinedFloatingLabel: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let label: String?
    let floating: Bool
    let isFocused: Bool
    let hasError: Bool
    let enabled: Bool
    let labelX: CGFloat
    let floatX: CGFloat
    let trailingSpace: CGFloat
    var floatTrailingSpace: CGFloat = 16 + 4
    let radius: CGFloat
    let fill: Color
    let borderColor: Color
    let borderWidth: CGFloat

    @State private var labelWidth: CGFloat = 0

    private static let scale: CGFloat = 0.75
    private static let gapPadding: CGFloat = 4

    func body(content: Content) -> some View {
        let scheme = MaterialScheme.of(colorScheme)
        let t: CGFloat = floating ? 1 : 0
        let color: Color = {
            if !enabled { return scheme.onSurface.withValues(alpha: 0.38) }
            if hasError { return scheme.error }
            if floating && isFocused { return scheme.primary }
            return scheme.onSurfaceVariant
        }()
        let base = TextStyle.bodyLarge
        let boxHeight = (base.fontSize ?? 16) * (base.height ?? 1.5)
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius).fill(fill)
                    if borderWidth > 0 {
                        OutlineGapBorder(
                            radius: radius,
                            lineWidth: borderWidth,
                            gapStart: floatX - Self.gapPadding,
                            gapExtent: label == nil ? 0 : (labelWidth * Self.scale + Self.gapPadding * 2) * t
                        )
                        .stroke(borderColor, lineWidth: borderWidth)
                    }
                }
            )
            .overlay(alignment: .topLeading) {
                if let label {
                    GeometryReader { geo in
                        let trailing = trailingSpace + (floatTrailingSpace - trailingSpace) * t
                        let available = max(0, geo.size.width - labelX - trailing)
                        let scale = 1 - (1 - Self.scale) * t
                        Text(label)
                            .style(base.copyWith(color: color))
                            .lineLimit(1)
                            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { labelWidth = $0 }
                            .frame(maxWidth: available / scale, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .scaleEffect(scale, anchor: .topLeading)
                            .offset(
                                x: labelX + (floatX - labelX) * t,
                                y: (geo.size.height - boxHeight) / 2 * (1 - t) + (-(boxHeight * Self.scale) / 2 + borderWidth / 2) * t
                            )
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .animation(Animation.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.167), value: floating)
            .animation(Animation.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.167), value: isFocused)
    }
}

enum OutlinedPickerTrailing {
    case none
    case icon(IconData)
    case dropdownArrow
}

struct OutlinedPickerField<Value: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let isEmpty: Bool
    var prefixIcon: IconData? = nil
    var trailing: OutlinedPickerTrailing = .none
    var minContentHeight: CGFloat = 0
    let fill: Color
    let borderColor: Color
    var errorText: String? = nil
    var enabled = true
    let onTap: (() -> Void)?
    @ViewBuilder let value: () -> Value

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let isDark = colorScheme == .dark
        let hasError = errorText != nil
        let labelX: CGFloat = prefixIcon != nil ? 48 + 4 : 16 + 4
        let suffixSpace: CGFloat = {
            switch trailing {
            case .icon: return 4 + 48
            case .dropdownArrow: return 4 + 24 + 12
            case .none: return 16 + 4
            }
        }()
        VStack(alignment: .leading, spacing: 0) {
            InkWell(radius: 12, onTap: onTap) {
                HStack(spacing: 0) {
                    if let prefixIcon {
                        Icon(prefixIcon, size: 20, color: enabled ? scheme.onSurfaceVariant : scheme.onSurface.withValues(alpha: 0.38))
                            .frame(minWidth: 48, minHeight: 48)
                        Spacer().frame(width: 4)
                    } else {
                        Spacer().frame(width: 16 + 4)
                    }
                    Group {
                        if isEmpty {
                            Color.clear.frame(height: 0)
                        } else {
                            value()
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: minContentHeight, alignment: .leading)
                    .padding(.vertical, 14)
                    switch trailing {
                    case let .icon(icon):
                        Spacer().frame(width: 4)
                        Icon(icon, size: 24, color: !enabled ? scheme.onSurface.withValues(alpha: 0.38) : (hasError ? scheme.error : scheme.onSurfaceVariant))
                            .frame(minWidth: 48, minHeight: 48)
                    case .dropdownArrow:
                        Spacer().frame(width: 4)
                        Icon(
                            Icons.arrow_drop_down,
                            size: 24,
                            color: enabled ? (isDark ? Colors.white70 : AppColors.grey700) : (isDark ? Color.white.withValues(alpha: 0.1) : AppColors.grey400)
                        )
                        .padding(.trailing, 12)
                    case .none:
                        Spacer().frame(width: 16 + 4)
                    }
                }
                .frame(minHeight: 48)
                .modifier(OutlinedFloatingLabel(
                    label: label,
                    floating: !isEmpty,
                    isFocused: false,
                    hasError: hasError,
                    enabled: enabled,
                    labelX: labelX,
                    floatX: 16 + 4,
                    trailingSpace: suffixSpace,
                    radius: 12,
                    fill: fill,
                    borderColor: hasError ? scheme.error : borderColor,
                    borderWidth: 1
                ))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(label))
            .accessibilityAddTraits(onTap != nil ? [.isButton] : [])
            if let errorText {
                Text(errorText)
                    .style(TextStyle.bodySmall.copyWith(color: scheme.error))
                    .padding(EdgeInsets.fromLTRB(16, 4, 16, 0))
            }
        }
    }
}
