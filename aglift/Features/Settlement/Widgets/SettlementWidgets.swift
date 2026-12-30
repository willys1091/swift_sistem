import SwiftUI

let kSettlementAccent = Color(hex: 0xFF0288D1)
let kSettlementAccentDark = Color(hex: 0xFF01579B)
let kSettlementAdvanceColor = Color(hex: 0xFFF57C00)

func settlementStatusColor(_ status: String) -> Color {
    switch status {
    case "draft": return AppColors.textSecondary
    case "active": return kSettlementAdvanceColor
    case "on progress": return AppColors.info
    case "approved": return AppColors.success
    case "rejected": return AppColors.error
    case "paid": return kSettlementAccent
    case "done": return AppColors.teal
    default: return AppColors.textSecondary
    }
}

func settlementStatusLabel(_ status: String) -> String {
    switch status {
    case "draft": return L10n.settlementStatusDraft
    case "active": return L10n.settlementStatusActive
    case "on progress": return L10n.settlementStatusOnProgress
    case "approved": return L10n.settlementStatusApproved
    case "rejected": return L10n.settlementStatusRejected
    case "paid": return L10n.settlementStatusPaid
    case "done": return L10n.settlementStatusDone
    default: return status
    }
}

func settlementStatusFilters() -> [(String?, String)] {
    [
        (nil, L10n.all),
        ("draft", L10n.settlementStatusDraft),
        ("active", L10n.settlementStatusActive),
        ("on progress", L10n.settlementStatusOnProgress),
        ("approved", L10n.settlementStatusApproved),
        ("rejected", L10n.settlementStatusRejected),
        ("paid", L10n.settlementStatusPaid),
        ("done", L10n.settlementStatusDone),
    ]
}

func settlementMoney(_ value: Double) -> String {
    CurrencyFormatter.toRupiah(value)
}

func settlementDate(_ date: DateTime?) -> String {
    guard let date else { return "—" }
    return DateFormat("d MMM yyyy", L10n.languageCode == "en" ? "en_US" : "id_ID").format(date)
}

struct SettlementStatusPill: View {
    @Environment(\.colorScheme) private var colorScheme
    let status: String

    var body: some View {
        let color = settlementStatusColor(status)
        Text(settlementStatusLabel(status))
            .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(color)))
            .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
            .background(RoundedRectangle(cornerRadius: 20).fill(color.withValues(alpha: colorScheme == .dark ? 0.22 : 0.12)))
    }
}

struct SettlementEmptyState<Action: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let title: String
    var message: String? = nil
    let color: Color
    @ViewBuilder var action: () -> Action

    init(icon: IconData, title: String, message: String? = nil, color: Color = kSettlementAccent, @ViewBuilder action: @escaping () -> Action = { EmptyView() }) {
        self.icon = icon
        self.title = title
        self.message = message
        self.color = color
        self.action = action
    }

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(spacing: 0) {
            Icon(icon, size: 30, color: AppGlass.of(colorScheme).accentInk(color))
                .frame(width: 64, height: 64)
                .background(Circle().fill(color.withValues(alpha: isDark ? 0.2 : 0.1)))
            Spacer().frame(height: 14)
            Text(title)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
                .multilineTextAlignment(.center)
            if let message {
                Spacer().frame(height: 6)
                Text(message)
                    .style(TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white60 : AppColors.textSecondary, height: 1.4))
                    .multilineTextAlignment(.center)
            }
            let actionView = action()
            if !(actionView is EmptyView) {
                Spacer().frame(height: 16)
                actionView
            }
        }
        .padding(EdgeInsets.symmetric(horizontal: 32, vertical: 24))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SettlementRetryButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let onPressed: () -> Void

    var body: some View {
        TextButtonView(foregroundColor: AppGlass.of(colorScheme).accentInk(AppColors.primary), onPressed: onPressed) {
            HStack(spacing: 0) {
                Icon(Icons.refresh_rounded, size: 18)
                Spacer().frame(width: 8)
                Text(L10n.retry).style(nil)
            }
        }
    }
}

struct SettlementSheetHandle: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(colorScheme == .dark ? Colors.white24 : AppColors.grey300)
            .frame(width: 40, height: 4)
            .frame(maxWidth: .infinity)
    }
}
