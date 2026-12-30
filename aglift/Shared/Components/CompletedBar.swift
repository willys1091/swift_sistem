import SwiftUI

struct CompletedBar: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let note: String
    var actionLabel: String? = nil
    var onAction: (() -> Void)? = nil
    var loading = false

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        let isDark = glass.isDark

        Wrap(spacing: 12, runSpacing: 6) {
            HStack(spacing: 0) {
                Icon(Icons.check_circle_rounded, size: 17, color: isDark ? Color(hex: 0xFF34D399) : Color(hex: 0xFF059669))
                Spacer().frame(width: 8)
                Text(title)
                    .style(fontSize: AppFontSize.body, fontWeight: .w600, color: glass.ink)
            }
            .padding(.vertical, 4)
            Text(note)
                .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2, height: 1.35))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 8)
            if let actionLabel {
                CapsuleKey(icon: Icons.undo_rounded, label: actionLabel, onPressed: onAction, compact: true, loading: loading)
            }
        }
        .padding(EdgeInsets.fromLTRB(14, 6, 6, 6))
        .padding(1)
        .background(RoundedRectangle(cornerRadius: 20).fill(isDark ? Color(hex: 0x1734D399) : Color(hex: 0x1410B981)))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(isDark ? Color(hex: 0x4234D399) : Color(hex: 0x4210B981), lineWidth: 1))
    }
}
