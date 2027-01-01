import SwiftUI

struct PressableStyle: ButtonStyle {
    var pressedOpacity: Double = 0.12
    var pressedColor: Color = .black
    var radius: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .fill(pressedColor.opacity(configuration.isPressed ? pressedOpacity : 0))
                    .allowsHitTesting(false)
            )
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct InkWell<Content: View>: View {
    var radius: CGFloat = 0
    var highlightColor: Color? = nil
    var onTap: (() -> Void)?
    var onLongPress: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme

    init(radius: CGFloat = 0, highlightColor: Color? = nil, onTap: (() -> Void)?, onLongPress: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.radius = radius
        self.highlightColor = highlightColor
        self.onTap = onTap
        self.onLongPress = onLongPress
        self.content = content
    }

    @Environment(\.tooltipGate) private var tooltipGate

    var body: some View {
        if onTap == nil && onLongPress == nil {
            content()
        } else {
            Button {
                if tooltipGate?.consumeTap() == true { return }
                onTap?()
            } label: {
                content().contentShape(RoundedRectangle(cornerRadius: radius))
            }
            .buttonStyle(PressableStyle(
                pressedOpacity: 1,
                pressedColor: highlightColor ?? (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)),
                radius: radius
            ))
            .simultaneousGesture(LongPressGesture().onEnded { _ in onLongPress?() }, isEnabled: onLongPress != nil)
        }
    }
}

struct CustomButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    var onPressed: (() -> Void)?
    var isLoading = false
    var isOutlined = false
    var color: Color? = nil
    var icon: IconData? = nil

    var body: some View {
        let buttonColor = color ?? AppColors.primary
        let enabled = !isLoading && onPressed != nil
        let colored = enabled || isLoading
        Button {
            onPressed?()
        } label: {
            buildChild(isOutlined ? buttonColor : AppColors.white)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isOutlined ? Color.clear : (colored ? buttonColor : Color(hex: 0x1F1D1B20)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(isOutlined ? buttonColor : Color.clear, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: (!isOutlined && enabled) ? Color.black.opacity(0.12) : .clear, radius: 1, y: 1)
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: isOutlined ? AppGlass.of(colorScheme).accentInk(buttonColor) : .white, radius: 12))
        .disabled(!enabled)
    }

    @ViewBuilder
    private func buildChild(_ contentColor: Color) -> some View {
        let enabled = !isLoading && onPressed != nil
        let fg = enabled ? (isOutlined ? AppGlass.of(colorScheme).accentInk(contentColor) : contentColor) : Color(hex: 0x611D1B20)
        let labelStyle = (isOutlined ? TextStyle.labelLarge : TextStyle.elevatedButton).copyWith(color: fg)
        if isLoading {
            CircularProgressIndicator(color: contentColor, strokeWidth: 2, size: 20)
        } else if let icon {
            HStack(spacing: 8) {
                Icon(icon, size: 18, color: fg)
                Text(label).style(labelStyle)
            }
        } else {
            Text(label).style(labelStyle)
        }
    }
}

struct ElevatedButtonView<Label: View>: View {
    var backgroundColor: Color = AppColors.primary
    var foregroundColor: Color = AppColors.white
    var minHeight: CGFloat = 48
    var radius: CGFloat = 12
    var padding: EdgeInsets = EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)
    var fullWidth = true
    var elevation: CGFloat = 1
    var onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let enabled = onPressed != nil
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.elevatedButton.copyWith(color: enabled ? foregroundColor : Color(hex: 0x611D1B20)))
                .iconTheme(color: enabled ? foregroundColor : Color(hex: 0x611D1B20), size: 18)
                .padding(padding)
                .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: minHeight)
                .background(RoundedRectangle(cornerRadius: radius).fill(enabled ? backgroundColor : Color(hex: 0x1F1D1B20)))
                .contentShape(RoundedRectangle(cornerRadius: radius))
                .shadow(color: enabled && elevation > 0 ? Color.black.opacity(0.12) : .clear, radius: elevation, y: elevation)
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor, radius: radius))
        .disabled(!enabled)
    }
}

struct TextButtonView<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var foregroundColor: Color? = nil
    var disabledForegroundColor: Color? = nil
    var padding: EdgeInsets = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    var minWidth: CGFloat = 64
    var minHeight: CGFloat = 40
    var tapTarget: CGFloat = 48
    var radius: CGFloat = 20
    var onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let fg = foregroundColor ?? scheme.textButtonForeground ?? scheme.primary
        let enabled = onPressed != nil
        let disabledFg = disabledForegroundColor ?? Color(hex: 0x611D1B20)
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: enabled ? fg : disabledFg))
                .iconTheme(color: enabled ? fg : disabledFg, size: 18)
                .padding(padding)
                .frame(minWidth: minWidth, minHeight: minHeight)
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: radius))
        .disabled(!enabled)
        .frame(minWidth: tapTarget, minHeight: tapTarget)
    }
}

struct IconButtonView: View {
    let icon: IconData
    var size: CGFloat = 24
    var color: Color? = nil
    var padding: CGFloat = 8
    var tooltip: String? = nil
    var onPressed: (() -> Void)?

    var body: some View {
        if let tooltip {
            MaterialTooltip(message: tooltip) { core }
        } else {
            core
        }
    }

    private var core: some View {
        IconButtonCore(icon: icon, size: size, color: color, padding: padding, onPressed: onPressed)
    }
}

private struct IconButtonCore: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tooltipGate) private var tooltipGate
    let icon: IconData
    let size: CGFloat
    let color: Color?
    let padding: CGFloat
    let onPressed: (() -> Void)?

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let fg = color ?? scheme.onSurfaceVariant
        Button {
            if tooltipGate?.consumeTap() == true { return }
            onPressed?()
        } label: {
            Icon(icon, size: size, color: onPressed == nil ? scheme.onSurface.withValues(alpha: 0.38) : fg)
                .padding(padding)
                .frame(minWidth: 48, minHeight: 48)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: 24))
        .disabled(onPressed == nil)
    }
}
