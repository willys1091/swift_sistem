import SwiftUI

struct ActivityReactionCount: View {
    let icon: IconData
    let count: Int
    let active: Bool
    let color: Color
    let isDark: Bool

    var body: some View {
        let bg = active
            ? color.withValues(alpha: 0.12)
            : (isDark
                ? Color.white.withValues(alpha: 0.06)
                : Color.black.withValues(alpha: 0.04))
        let fg = active
            ? AppGlass.of(isDark ? .dark : .light).chipInk(color)
            : (isDark
                ? Color.white.withValues(alpha: 0.4)
                : AppGlass.light.ink2)

        HStack(alignment: .center, spacing: 0) {
            Icon(icon, size: 11, color: fg)
            Spacer().frame(width: 2)
            Text("\(count)")
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: fg))
        }
        .padding(.symmetric(horizontal: 6, vertical: 2))
        .background(RoundedRectangle(cornerRadius: 20).fill(bg))
    }
}

struct ActivityReactionButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let label: String
    let count: Int
    let active: Bool
    let color: Color
    let isDark: Bool
    let loading: Bool
    let onTap: () -> Void
    var onTapCount: (() -> Void)? = nil

    var body: some View {
        let bg = active
            ? color.withValues(alpha: 0.12)
            : (isDark
                ? Color.white.withValues(alpha: 0.05)
                : Color.black.withValues(alpha: 0.04))
        let fg = active
            ? AppGlass.of(colorScheme).chipInk(color)
            : (isDark
                ? Color.white.withValues(alpha: 0.5)
                : AppGlass.of(colorScheme).ink2)
        let dividerColor = active
            ? color.withValues(alpha: 0.20)
            : (isDark
                ? Color.white.withValues(alpha: 0.08)
                : Color.black.withValues(alpha: 0.08))
        let showCount = count > 0 && onTapCount != nil

        HStack(alignment: .center, spacing: 0) {
            InkWell(onTap: loading ? nil : {
                HapticFeedback.lightImpact()
                onTap()
            }) {
                HStack(alignment: .center, spacing: 0) {
                    if loading {
                        CircularProgressIndicator(color: fg, strokeWidth: 1.5, size: 14)
                            .frame(width: 14, height: 14)
                    } else {
                        Icon(icon, size: 16, color: fg)
                    }
                    Spacer().frame(width: 6)
                    Text(label)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: fg))
                }
                .padding(.symmetric(vertical: 10))
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .frame(maxWidth: .infinity)

            ZStack {
                if showCount {
                    HStack(alignment: .center, spacing: 0) {
                        Rectangle()
                            .fill(dividerColor)
                            .frame(width: 1, height: 28)
                        InkWell(onTap: onTapCount) {
                            Text("\(count)")
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                                .padding(.symmetric(horizontal: 12, vertical: 10))
                        }
                    }
                    .id(count)
                    .transition(.opacity.combined(with: .scale(scale: 0)))
                }
            }
            .animation(.linear(duration: 0.2), value: count)
            .animation(.linear(duration: 0.2), value: showCount)
        }
        .padding(1)
        .background(RoundedRectangle(cornerRadius: 10).fill(bg))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(active ? color.withValues(alpha: 0.30) : Color.clear, lineWidth: 1)
        )
    }
}
