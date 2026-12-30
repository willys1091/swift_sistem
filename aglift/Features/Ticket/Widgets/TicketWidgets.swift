import SwiftUI
import UIKit

let kTicketAccent = Color(hex: 0xFFFF7043)
let kTicketAccentDark = Color(hex: 0xFFBF360C)

/// Warna status "review". Nilainya tetap dan sengaja tidak ikut aksen merek,
/// supaya tetap beda dari "open" yang biru.
let kTicketStatusReview = Color(hex: 0xFF9B8EFF)

private func normStatus(_ status: String) -> String {
    status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
}

func ticketStatusColor(_ status: String) -> Color {
    switch normStatus(status) {
    case "open":
        return AppColors.info
    case "pending":
        return AppColors.warning
    case "on progress":
        return kTicketAccent
    case "review":
        return kTicketStatusReview
    case "approved":
        return AppColors.success
    case "rejected":
        return AppColors.error
    case "resolved":
        return AppColors.success
    case "closed":
        return AppColors.textDisabled
    default:
        return AppColors.textSecondary
    }
}

func ticketStatusLabel(_ status: String) -> String {
    switch normStatus(status) {
    case "open":
        return L10n.ticketStatusOpen
    case "pending":
        return L10n.ticketStatusPending
    case "on progress":
        return L10n.ticketStatusOnProgress
    case "review":
        return L10n.ticketStatusReview
    case "approved":
        return L10n.ticketStatusApproved
    case "rejected":
        return L10n.ticketStatusRejected
    case "resolved":
        return L10n.ticketStatusResolved
    case "closed":
        return L10n.ticketStatusClosed
    default:
        return status
    }
}

func ticketStatusFilters() -> [(String?, String)] {
    [
        (nil, L10n.all),
        ("open", L10n.ticketStatusOpen),
        ("pending", L10n.ticketStatusPending),
        ("on progress", L10n.ticketStatusOnProgress),
        ("review", L10n.ticketStatusReview),
        ("approved", L10n.ticketStatusApproved),
        ("rejected", L10n.ticketStatusRejected),
        ("resolved", L10n.ticketStatusResolved),
        ("closed", L10n.ticketStatusClosed),
    ]
}

func ticketPriorityColor(_ priority: String) -> Color {
    switch priority.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
    case "low":
        return AppColors.success
    case "medium":
        return AppColors.info
    case "high":
        return AppColors.warning
    case "urgent":
        return AppColors.error
    default:
        return AppColors.textSecondary
    }
}

func ticketPriorityLabel(_ priority: String) -> String {
    switch priority.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
    case "low":
        return L10n.ticketPriorityLow
    case "medium":
        return L10n.ticketPriorityMedium
    case "high":
        return L10n.ticketPriorityHigh
    case "urgent":
        return L10n.ticketPriorityUrgent
    default:
        return priority
    }
}

struct TicketBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color
    var icon: IconData? = nil

    var body: some View {
        // Teks kecil di atas tint warnanya sendiri: pakai tinta yang terbaca.
        let ink = AppGlass.of(colorScheme).chipInk(color)
        HStack(spacing: 0) {
            if let icon {
                Icon(icon, size: 10, color: ink)
                Spacer().frame(width: 2)
            }
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: ink, letterSpacing: 0.3))
                .lineLimit(1)
        }
        .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 2))
        .background(RoundedRectangle(cornerRadius: 6).fill(color.withValues(alpha: 0.12)))
    }
}

struct TicketMiniAvatar: View {
    let name: String
    var size: CGFloat = 32
    var imageUrl: String? = nil

    private var initials: String {
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: #/\s+/#, omittingEmptySubsequences: false)
            .map(String.init)
        if parts.count >= 2 && !parts[0].isEmpty && !parts[1].isEmpty {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        return !name.isEmpty ? String(name.prefix(1)).uppercased() : "?"
    }

    private var hasImage: Bool {
        guard let imageUrl else { return false }
        return imageUrl.hasPrefix("http://") || imageUrl.hasPrefix("https://")
    }

    var body: some View {
        if hasImage, let imageUrl {
            CachedNetworkImage(
                imageUrl: imageUrl,
                contentMode: .fill,
                placeholder: { initialsView },
                errorWidget: { initialsView }
            )
            .frame(width: size, height: size)
            .clipShape(Circle())
        } else {
            initialsView
        }
    }

    private var initialsView: some View {
        Text(initials)
            .style(TextStyle(fontSize: size * 0.34, fontWeight: .w800, color: .white))
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: [kTicketAccent, kTicketAccentDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }
}

struct TicketMaxWidth: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let width = min(proposal.width ?? .infinity, maxWidth)
        return child.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        child.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

struct TicketTextButton<Label: View>: View {
    var foregroundColor: Color? = nil
    let onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        TextButtonView(
            foregroundColor: foregroundColor,
            padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12),
            minHeight: 40,
            radius: 20,
            onPressed: onPressed
        ) {
            label().frame(minWidth: 40)
        }
        .frame(minHeight: 48)
    }
}

struct TicketElevatedButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let backgroundColor: Color
    var foregroundColor: Color = .white
    var verticalPadding: CGFloat = 0
    var radius: CGFloat = 12
    let onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let bg = enabled ? backgroundColor : scheme.onSurface.withValues(alpha: 0.12)
        let fg = enabled ? foregroundColor : scheme.onSurface.withValues(alpha: 0.38)
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.elevatedButton.copyWith(color: fg))
                .iconTheme(color: fg, size: 18)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(RoundedRectangle(cornerRadius: radius).fill(bg))
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor, radius: radius))
        .disabled(!enabled)
    }
}

struct TicketListTile<Leading: View, Title: View, Trailing: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let onTap: () -> Void
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let title: () -> Title
    @ViewBuilder let trailing: () -> Trailing

    init(
        onTap: @escaping () -> Void,
        @ViewBuilder leading: @escaping () -> Leading = { EmptyView() },
        @ViewBuilder title: @escaping () -> Title,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.onTap = onTap
        self.leading = leading
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        InkWell(radius: 0, onTap: onTap) {
            HStack(spacing: 0) {
                if Leading.self != EmptyView.self {
                    leading()
                        .frame(minWidth: 24, alignment: .leading)
                    Spacer().frame(width: 16)
                }
                title()
                    .replaceDefaultTextStyle(TextStyle.bodyLarge.copyWith(color: scheme.onSurface))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if Trailing.self != EmptyView.self {
                    Spacer().frame(width: 16)
                    trailing()
                }
            }
            .iconTheme(color: scheme.onSurfaceVariant)
            .padding(.leading, 16)
            .padding(.trailing, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
    }
}

struct TicketSheetHandle: View {
    let isDark: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(isDark ? Colors.white24 : AppColors.grey300)
            .frame(width: 36, height: 4)
    }
}

struct TicketShrinkWrapScroll<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            content()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .frame(maxHeight: contentHeight)
    }
}

func ticketUnfocus() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
