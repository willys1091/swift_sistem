import SwiftUI

@MainActor
func showSettlementAdvancePicker() async -> SettlementModel? {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    return await Presenter.showModalBottomSheet(
        isScrollControlled: true,
        backgroundColor: .clear,
        topRadius: 0
    ) {
        SettlementAdvancePickerSheet()
    } as? SettlementModel
}

private struct SettlementAdvancePickerSheet: View {
    @Environment(SettlementViewModel.self) private var provider
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding

    @State private var advances: [SettlementAdvance]?
    @State private var error: String?
    @State private var createError: String?
    @State private var creatingId: Int?

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white60 : AppColors.textSecondary
        VStack(alignment: .leading, spacing: 0) {
            SettlementSheetHandle()
                .padding(.top, 10)
                .padding(.bottom, 14)
            Text(L10n.settlementPickAdvance)
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: fg))
                .padding(.horizontal, 20)
            Spacer().frame(height: 4)
            Text(L10n.settlementPickAdvanceHint)
                .style(TextStyle(fontSize: AppFontSize.body, color: muted))
                .padding(.horizontal, 20)
            if let createError {
                Text(createError)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.error))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.error.withValues(alpha: 0.1)))
                    .padding(EdgeInsets.fromLTRB(16, 12, 16, 0))
                    .accessibilityAddTraits(.updatesFrequently)
            }
            Spacer().frame(height: 12)
            content
        }
        .padding(.bottom, screenPadding.bottom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(maxHeight: screenSize.height * 0.75, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22)
                .fill(AppGlass.of(colorScheme).sheet)
        )
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if advances == nil && error == nil {
            CircularProgressIndicator(color: AppColors.primary)
                .padding(.vertical, 48)
                .frame(maxWidth: .infinity)
        } else if let error {
            SettlementEmptyState(icon: Icons.cloud_off_rounded, title: error) {
                SettlementRetryButton { Task { await load() } }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else if let advances, advances.isEmpty {
            SettlementEmptyState(
                icon: Icons.payments_rounded,
                title: L10n.settlementNoAdvance,
                message: L10n.settlementNoAdvanceHint
            )
            .fixedSize(horizontal: false, vertical: true)
        } else if let advances {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(advances) { advance in
                        SettlementAdvanceTile(
                            advance: advance,
                            busy: creatingId == advance.id,
                            enabled: creatingId == nil
                        ) {
                            Task { await create(advance) }
                        }
                    }
                }
                .padding(EdgeInsets.fromLTRB(16, 4, 16, 16))
            }
            .scrollIndicators(.hidden)
        }
    }

    private func load() async {
        advances = nil
        error = nil
        let (items, failure) = await provider.fetchAvailableAdvances()
        advances = items
        error = failure
    }

    private func create(_ advance: SettlementAdvance) async {
        if creatingId != nil { return }
        creatingId = advance.id
        createError = nil
        let (settlement, failure) = await provider.createFromAdvance(advance)
        if let settlement {
            modal?.pop(settlement)
            return
        }
        creatingId = nil
        createError = failure
        if let failure { AccessibilityNotification.Announcement(failure).post() }
    }
}

private struct SettlementAdvanceTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let advance: SettlementAdvance
    let busy: Bool
    let enabled: Bool
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        InkWell(radius: 14, onTap: enabled ? onTap : nil) {
            HStack(spacing: 0) {
                Icon(Icons.payments_rounded, size: 21, color: kSettlementAdvanceColor)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(kSettlementAdvanceColor.withValues(alpha: isDark ? 0.22 : 0.12)))
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text(advance.itemName.isEmpty ? advance.code : advance.itemName)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                        .lineLimit(2)
                    Spacer().frame(height: 4)
                    Text("\(advance.code) · \(settlementDate(advance.purchaseDate))")
                        .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(width: 10)
                if busy {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 20)
                } else {
                    Text(settlementMoney(advance.price))
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14).fill(isDark ? Color.white.withValues(alpha: 0.04) : AppColors.background))
        }
    }
}
