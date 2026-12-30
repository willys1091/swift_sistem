import SwiftUI

struct MaterialCheckbox: View {
    @Environment(\.colorScheme) private var colorScheme
    let value: Bool
    var activeColor: Color? = nil
    var checkColor: Color = .white
    var borderColor: Color? = nil
    var size: CGFloat = 18
    var radius: CGFloat = 2
    var onChanged: ((Bool) -> Void)?

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let active = activeColor ?? scheme.primary
        Button {
            onChanged?(!value)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: radius)
                    .fill(value ? active : Color.clear)
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(value ? active : (borderColor ?? scheme.onSurfaceVariant), lineWidth: 2)
                if value {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.6, weight: .bold))
                        .foregroundStyle(checkColor)
                }
            }
            .frame(width: size, height: size)
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(onChanged == nil)
        .animation(.easeOut(duration: 0.15), value: value)
    }
}

struct AdaptiveSwitch: View {
    @Environment(\.colorScheme) private var colorScheme
    let value: Bool
    var activeColor: Color = AppColors.primary
    var activeTrackColor: Color? = nil
    var onChanged: ((Bool) -> Void)?

    @State private var dragT: Double?

    var body: some View {
        let isDark = colorScheme == .dark
        let inactiveTrack = Color(.sRGB, red: 120.0 / 255.0, green: 120.0 / 255.0, blue: 128.0 / 255.0, opacity: (isDark ? 81.0 : 40.0) / 255.0)
        AdaptiveSwitchPaint(
            t: dragT ?? (value ? 1 : 0),
            isOn: value,
            inactiveTrack: inactiveTrack,
            activeTrack: activeTrackColor ?? activeColor.withValues(alpha: 128.0 / 255.0),
            inactiveThumb: .white,
            activeThumb: activeColor
        )
        .animation(.linear(duration: 0.14), value: value)
        .opacity(onChanged == nil ? 0.5 : 1)
        .contentShape(Rectangle())
        .onTapGesture { onChanged?(!value) }
        .gesture(
            DragGesture(minimumDistance: 18)
                .onChanged { g in
                    let dx = g.translation.width
                    let travelled = dx > 0 ? max(0, dx - 18) : min(0, dx + 18)
                    dragT = min(1, max(0, (value ? 1 : 0) + Double(travelled / 20)))
                }
                .onEnded { _ in
                    let p = dragT ?? (value ? 1 : 0)
                    withAnimation(.linear(duration: 0.14)) { dragT = nil }
                    if (p >= 0.5) != value { onChanged?(!value) }
                },
            isEnabled: onChanged != nil
        )
        .accessibilityElement()
        .accessibilityValue(value ? "1" : "0")
        .accessibilityAddTraits(.isToggle)
        .accessibilityAction { onChanged?(!value) }
        .disabled(onChanged == nil)
    }
}

private struct AdaptiveSwitchPaint: View, Animatable {
    var t: Double
    let isOn: Bool
    let inactiveTrack: Color
    let activeTrack: Color
    let inactiveThumb: Color
    let activeThumb: Color

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        let colorValue = isOn ? MaterialCurves.easeOut(t) : MaterialCurves.easeIn(t)
        let trackShape = RoundedRectangle(cornerRadius: 15.5)
        let thumbX = 15.5 + 20 * CGFloat(t) - 14
        ZStack(alignment: .topLeading) {
            trackShape
                .fill(lerpSwitchColor(inactiveTrack, activeTrack, colorValue))
                .frame(width: 51, height: 31)
            ZStack(alignment: .topLeading) {
                Circle()
                    .fill(Color(hex: 0x26000000))
                    .frame(width: 28, height: 28)
                    .offset(x: thumbX, y: 1.5 + 3)
                    .blur(radius: flutterShadowRadius(8))
                Circle()
                    .fill(Color(hex: 0x0F000000))
                    .frame(width: 28, height: 28)
                    .offset(x: thumbX, y: 1.5 + 3)
                    .blur(radius: flutterShadowRadius(1))
                Circle()
                    .fill(Color(hex: 0x0A000000))
                    .frame(width: 29, height: 29)
                    .offset(x: thumbX - 0.5, y: 1)
                Circle()
                    .fill(lerpSwitchColor(inactiveThumb, activeThumb, colorValue))
                    .frame(width: 28, height: 28)
                    .offset(x: thumbX, y: 1.5)
            }
            .frame(width: 51, height: 31, alignment: .topLeading)
            .clipShape(trackShape)
        }
        .frame(width: 51, height: 31, alignment: .topLeading)
        .padding(4.5)
        .frame(width: 60, height: 40)
    }
}

private func lerpSwitchColor(_ a: Color, _ b: Color, _ t: Double) -> Color {
    var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
    var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
    UIColor(a).getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
    UIColor(b).getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
    let k = CGFloat(t)
    return Color(
        .sRGB,
        red: Double(r1 + (r2 - r1) * k),
        green: Double(g1 + (g2 - g1) * k),
        blue: Double(b1 + (b2 - b1) * k),
        opacity: Double(min(1, max(0, a1 + (a2 - a1) * k)))
    )
}

struct ChipView<Label: View, Avatar: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color? = nil
    var borderColor: Color? = nil
    var radius: CGFloat = 8
    var padding: EdgeInsets = EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
    var onDeleted: (() -> Void)? = nil
    var deleteIconColor: Color? = nil
    var onTap: (() -> Void)? = nil
    @ViewBuilder let avatar: () -> Avatar
    @ViewBuilder let label: () -> Label

    init(
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        radius: CGFloat = 8,
        padding: EdgeInsets = EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8),
        onDeleted: (() -> Void)? = nil,
        deleteIconColor: Color? = nil,
        onTap: (() -> Void)? = nil,
        @ViewBuilder avatar: @escaping () -> Avatar = { EmptyView() },
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.backgroundColor = backgroundColor
        self.borderColor = borderColor
        self.radius = radius
        self.padding = padding
        self.onDeleted = onDeleted
        self.deleteIconColor = deleteIconColor
        self.onTap = onTap
        self.avatar = avatar
        self.label = label
    }

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        HStack(spacing: 8) {
            avatar()
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: scheme.onSurfaceVariant))
            if let onDeleted {
                Button(action: onDeleted) {
                    Icon(Icons.close_rounded, size: 18, color: deleteIconColor ?? scheme.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(padding)
        .frame(minHeight: 32)
        .background(RoundedRectangle(cornerRadius: radius).fill(backgroundColor ?? Color.clear))
        .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(borderColor ?? scheme.outlineVariant, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: radius))
        .pressable(enabled: onTap != nil) { onTap?() }
    }
}

struct PopupMenuItemData<T> {
    let value: T
    let enabled: Bool
    let content: AnyView

    init<V: View>(value: T, enabled: Bool = true, @ViewBuilder content: () -> V) {
        self.value = value
        self.enabled = enabled
        self.content = AnyView(content())
    }
}

struct AnchorFrameReader: ViewModifier {
    @Binding var frame: CGRect

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    }
}

extension View {
    func readGlobalFrame(_ frame: Binding<CGRect>) -> some View {
        modifier(AnchorFrameReader(frame: frame))
    }
}

enum PopupMenu {
    static func show<T>(
        anchor: CGRect,
        items: [PopupMenuItemData<T>],
        color: Color? = nil,
        radius: CGFloat = 4,
        offset: CGSize = .zero,
        minWidth: CGFloat = 112,
        maxWidth: CGFloat = 280
    ) async -> T? {
        let result = await Presenter.showFullScreen(transition: .opacity, duration: 0.15) {
            PopupMenuOverlay(anchor: anchor, items: items, color: color, radius: radius, offset: offset, minWidth: minWidth, maxWidth: maxWidth)
        }
        return result as? T
    }
}

private struct PopupMenuOverlay<T>: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenPadding) private var screenPadding
    let anchor: CGRect
    let items: [PopupMenuItemData<T>]
    let color: Color?
    let radius: CGFloat
    let offset: CGSize
    let minWidth: CGFloat
    let maxWidth: CGFloat
    @State private var menuSize: CGSize = .zero

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        GeometryReader { proxy in
            let screen = proxy.frame(in: .global)
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { modal?.pop() }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        Button {
                            modal?.pop(item.value)
                        } label: {
                            item.content
                                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: scheme.onSurface))
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle(pressedOpacity: 0.08, pressedColor: scheme.onSurface))
                        .disabled(!item.enabled)
                        .opacity(item.enabled ? 1 : 0.38)
                    }
                }
                .padding(.vertical, 8)
                .frame(minWidth: minWidth, maxWidth: maxWidth)
                .fixedSize()
                .background(RoundedRectangle(cornerRadius: radius).fill(color ?? AppGlass.of(colorScheme).menu))
                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { menuSize = $0 }
                .offset(position(screen: screen))
            }
        }
        .ignoresSafeArea()
    }

    private func position(screen: CGRect) -> CGSize {
        var x = anchor.maxX - menuSize.width + offset.width
        var y = anchor.minY + offset.height
        x = min(max(8, x), screen.width - menuSize.width - 8)
        y = min(max(screenPadding.top + 8, y), screen.height - menuSize.height - 8)
        return CGSize(width: x - screen.minX, height: y - screen.minY)
    }
}
