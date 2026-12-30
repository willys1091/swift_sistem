import SwiftUI

struct MoreScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    var onSelectTab: ((NavItem) -> Void)? = nil

    var body: some View {
        let isDark = colorScheme == .dark
        let sections: [(String, [MenuGridItem])] = [
            (L10n.moreSectionWork, [
                MenuGridItem(icon: Icons.task_alt_rounded, label: L10n.myTask, color: AppColors.primary) {
                    onSelectTab?(.myTask)
                },
                MenuGridItem(icon: Icons.pending_actions_rounded, label: L10n.approvalTitle, color: Color(hex: 0xFF8E24AA)) {
                    onSelectTab?(.approval)
                },
                MenuGridItem(icon: Icons.folder_special_rounded, label: L10n.project, color: Color(hex: 0xFF5C6BC0)) {
                    AppRouter.shared.push(ProjectScreen())
                },
                MenuGridItem(icon: Icons.confirmation_number_rounded, label: L10n.ticket, color: Color(hex: 0xFFFF7043)) {
                    AppRouter.shared.push(TicketScreen())
                },
            ]),
            (L10n.moreSectionFinance, [
                MenuGridItem(icon: Icons.account_balance_wallet_rounded, label: L10n.finance, color: Color(hex: 0xFF26A69A)) {
                    AppRouter.shared.push(FinanceScreen())
                },
                MenuGridItem(icon: Icons.payments_rounded, label: L10n.financeAdvance, color: Color(hex: 0xFFF57C00)) {
                    Task { await openFinanceRequests(.advance) }
                },
                MenuGridItem(icon: Icons.fact_check_rounded, label: L10n.financeSettlement, color: Color(hex: 0xFF0288D1)) {
                    AppRouter.shared.push(SettlementScreen())
                },
                MenuGridItem(icon: Icons.receipt_long_rounded, label: L10n.financeReimburseShort, color: Color(hex: 0xFFC2185B)) {
                    Task { await openFinanceRequests(.reimbursement) }
                },
                MenuGridItem(icon: Icons.savings_rounded, label: L10n.financePettyCash, color: Color(hex: 0xFF2E7D32)) {
                    Task { await openFinanceRequests(.pettyCash) }
                },
            ]),
            (L10n.moreSectionAccount, [
                MenuGridItem(icon: Icons.person_outline_rounded, label: L10n.profile, color: Color(hex: 0xFF546E7A)) {
                    onSelectTab?(.account)
                },
            ]),
        ]

        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { CustomAppBar(title: L10n.more) },
            body: {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(sections.enumerated()), id: \.offset) { i, section in
                            if i > 0 { Spacer().frame(height: 20) }
                            Text(section.0)
                                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Color.white : AppColors.textPrimary))
                            Spacer().frame(height: 12)
                            MenuGrid(items: section.1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(EdgeInsets.fromLTRB(16, 16, 16, 24))
                }
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)
            }
        )
    }
}
