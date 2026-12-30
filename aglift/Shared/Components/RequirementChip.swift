import SwiftUI

struct RequirementChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let label: String
    var onTap: (() -> Void)? = nil

    var body: some View {
        let isDark = AppGlass.of(colorScheme).isDark
        let ink = isDark ? Color(hex: 0xFFFCD34D) : Color(hex: 0xFF92400E)
        let fill = isDark ? Color(hex: 0x1AFBBF24) : Color(hex: 0x1AF59E0B)
        let edge = isDark ? Color(hex: 0x47FBBF24) : Color(hex: 0x52F59E0B)
        let pressed = isDark ? Color(hex: 0x14FBBF24) : Color(hex: 0x14F59E0B)

        InkWell(radius: 15, highlightColor: pressed, onTap: onTap) {
            HStack(spacing: 0) {
                Icon(icon, size: 14, color: ink)
                Spacer().frame(width: 6)
                RequirementChipLabel {
                    Text(label)
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w500, color: ink, height: 1.25))
                        .lineLimit(1)
                }
                if onTap != nil {
                    Spacer().frame(width: 6)
                    Icon(Icons.arrow_forward_rounded, size: 12, color: ink.withValues(alpha: 0.55))
                }
            }
            .padding(.horizontal, 12)
            .padding(1)
            .frame(height: 30)
            .contentShape(Capsule())
        }
        .background(Capsule().fill(fill))
        .overlay(Capsule().strokeBorder(edge, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(onTap != nil ? .isButton : [])
    }
}

private struct RequirementChipLabel: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(.unspecified)
        guard let width = proposal.width, ideal.width > width else { return ideal }
        let size = child.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}

struct RequirementList<Chips: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    @ViewBuilder let chips: () -> Chips

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        Wrap(spacing: 6, runSpacing: 6) {
            Text(label)
                .style(fontSize: AppFontSize.small, color: glass.ink2)
                .padding(.trailing, 2)
            chips()
        }
    }
}
