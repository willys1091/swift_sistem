import SwiftUI

enum CapsuleTone {
    case neutral, success, warning, danger
}

struct CapsuleColors: Equatable {
    let ink: Color
    let fill: Color
    let edge: Color

    static func of(_ colorScheme: ColorScheme, _ tone: CapsuleTone) -> CapsuleColors {
        let glass = AppGlass.of(colorScheme)
        let dark = glass.isDark
        switch tone {
        case .neutral:
            return CapsuleColors(ink: glass.ink, fill: glass.track, edge: glass.sep)
        case .success:
            return dark
                ? CapsuleColors(ink: Color(hex: 0xFF6EE7B7), fill: Color(hex: 0x2434D399), edge: Color(hex: 0x5934D399))
                : CapsuleColors(ink: Color(hex: 0xFF047857), fill: Color(hex: 0x1F10B981), edge: Color(hex: 0x6110B981))
        case .warning:
            return dark
                ? CapsuleColors(ink: Color(hex: 0xFFFCD34D), fill: Color(hex: 0x21FBBF24), edge: Color(hex: 0x54FBBF24))
                : CapsuleColors(ink: Color(hex: 0xFFB45309), fill: Color(hex: 0x1FF59E0B), edge: Color(hex: 0x66F59E0B))
        case .danger:
            return dark
                ? CapsuleColors(ink: Color(hex: 0xFFFCA5A5), fill: Color(hex: 0x21F87171), edge: Color(hex: 0x54F87171))
                : CapsuleColors(ink: Color(hex: 0xFFB91C1C), fill: Color(hex: 0x1AEF4444), edge: Color(hex: 0x59EF4444))
        }
    }
}

struct CapsuleKey: View {
    @Environment(\.colorScheme) private var colorScheme
    var icon: IconData? = nil
    var label: String? = nil
    var onPressed: (() -> Void)? = nil
    var tone: CapsuleTone = .neutral
    var colors: CapsuleColors? = nil
    var trailingIcon: IconData? = nil
    var compact = false
    var enabled = true
    var loading = false
    var tooltip: String? = nil

    var body: some View {
        let colors = self.colors ?? CapsuleColors.of(colorScheme, tone)
        let isDark = AppGlass.of(colorScheme).isDark
        let height: CGFloat = compact ? 30 : 36
        let iconOnly = label == nil
        let active = enabled && !loading && onPressed != nil
        let iconSize: CGFloat = compact ? 15 : 16

        let key = InkWell(radius: height / 2, highlightColor: colors.fill, onTap: active ? onPressed : nil) {
            content(colors: colors, iconOnly: iconOnly, iconSize: iconSize)
                .padding(1)
                .frame(width: iconOnly ? height : nil, height: height)
                .contentShape(Capsule())
        }
        .background(Capsule().fill(colors.fill))
        .overlay(Capsule().strokeBorder(colors.edge, lineWidth: 1))
        .shadowLayers(Capsule(), [
            BoxShadow(color: isDark ? Color(hex: 0x4D000000) : Color(hex: 0x0F0F172A), blurRadius: 2, offset: .offset(0, 1)),
        ])
        .overlay(CapsuleBevel(isDark: isDark))
        // 80%: teks hijau tetap >= 3:1 di tema terang (pada 55% hanya 2.08:1).
        .opacity(enabled ? 1 : 0.68)

        Group {
            if let tooltip {
                MaterialTooltip(message: tooltip) { key }
            } else {
                key
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(iconOnly ? (tooltip ?? "") : (label ?? ""))
        .accessibilityRespondsToUserInteraction(active)
    }

    @ViewBuilder
    private func content(colors: CapsuleColors, iconOnly: Bool, iconSize: CGFloat) -> some View {
        let lead: AnyView? = loading
            ? AnyView(CircularProgressIndicator(color: colors.ink, strokeWidth: 2, size: iconSize - 2))
            : icon.map { AnyView(Icon($0, size: iconSize, color: colors.ink)) }
        if iconOnly {
            lead
        } else {
            HStack(spacing: 0) {
                if let lead {
                    lead
                    Spacer().frame(width: 6)
                }
                Text(label ?? "")
                    .style(TextStyle(fontSize: compact ? AppFontSize.small : AppFontSize.body, fontWeight: .w600, color: colors.ink, height: 1.25))
                    .lineLimit(1)
                if let trailingIcon {
                    Spacer().frame(width: 2)
                    Icon(trailingIcon, size: iconSize - 2, color: colors.ink.withValues(alpha: 0.6))
                }
            }
            .padding(.horizontal, compact ? 12 : 16)
        }
    }
}

private struct CapsuleBevel: View {
    let isDark: Bool

    var body: some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
            let r = max(0, size.height / 2 - 1)
            let shape = RoundedRectangle(cornerRadius: r, style: .circular)
            let path = shape.path(in: rect)
            ctx.clip(to: path)
            var crescent = Path()
            crescent.addPath(path)
            crescent.addPath(shape.path(in: rect.offsetBy(dx: 0, dy: 1)))
            ctx.fill(crescent, with: .color(isDark ? Color(hex: 0x14FFFFFF) : Color(hex: 0x8CFFFFFF)), style: FillStyle(eoFill: true))
        }
        .allowsHitTesting(false)
    }
}
