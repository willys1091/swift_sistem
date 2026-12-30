import SwiftUI

struct MenuGridItem {
    let icon: IconData
    let label: String
    let color: Color
    let onTap: () -> Void
}

struct MenuGrid: View {
    @Environment(\.colorScheme) private var colorScheme
    let items: [MenuGridItem]
    var columns = 4

    var body: some View {
        let isDark = colorScheme == .dark
        let rows = stride(from: 0, to: items.count, by: columns).map { Array(items[$0..<min($0 + columns, items.count)]) }

        GlassSurface(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 14), width: .infinity, alignment: .center) {
            VStack(spacing: 14) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, item in
                            MenuGridCell(item: item, isDark: isDark)
                        }
                        ForEach(row.count..<columns, id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
        }
    }
}

private struct MenuGridCell: View {
    let item: MenuGridItem
    let isDark: Bool

    var body: some View {
        VStack(spacing: 0) {
            Icon(item.icon, size: 22, color: AppGlass.of(isDark ? .dark : .light).accentInk(item.color))
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 14).fill(item.color.withValues(alpha: isDark ? 0.2 : 0.12)))
            Spacer().frame(height: 6)
            Text(item.label)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: isDark ? Color.white : AppColors.textPrimary))
                .lineLimit(1)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .pressable(action: item.onTap)
    }
}
