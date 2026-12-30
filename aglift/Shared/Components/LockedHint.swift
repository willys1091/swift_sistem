import SwiftUI

struct LockedHint: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        HStack(spacing: 0) {
            Icon(Icons.lock_rounded, size: 13, color: glass.ink2.withValues(alpha: 0.8))
            Spacer().frame(width: 6)
            Text(label)
                .style(fontSize: AppFontSize.small, color: glass.ink2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .padding(1)
        .background(Capsule().fill(glass.inset))
        .overlay(Capsule().strokeBorder(glass.sep, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}
