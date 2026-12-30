import SwiftUI

struct FinanceRequestDetailScreen: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom
    let requestId: Int

    @State private var didInit = false

    init(requestId: Int) {
        self.requestId = requestId
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let kind = provider.kind
        let item = provider.current?.id == requestId ? provider.current : nil
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: {
                        Text(item?.code ?? kind.title)
                            .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: fg))
                    },
                    leading: {
                        IconButtonView(icon: Icons.arrow_back_ios_new_rounded, size: 20, color: fg, tooltip: L10n.back) {
                            AppRouter.shared.pop()
                        }
                    },
                    actions: {
                        if let item, item.isDraft {
                            FinanceRequestToolbarIconButton(
                                icon: Icons.edit_rounded,
                                color: isDark ? Colors.white70 : AppColors.textSecondary,
                                tooltip: L10n.financeRequestEditDraft,
                                onPressed: provider.isBusy ? nil : { Task { await edit(item) } }
                            )
                        }
                    }
                )
            },
            body: { content(item, kind: kind, fg: fg) },
            bottomNavigationBar: {
                if let item {
                    actionBar(item, isDark: isDark)
                }
            }
        )
        .onAppear {
            guard !didInit else { return }
            didInit = true
            Task { await provider.fetchDetail(requestId) }
            #if DEBUG
            if let note = DebugLaunch.consume("AGLIFT_NOTE_DIALOG") {
                DebugLaunch.after(4.0) {
                    if note == "submit" {
                        if let item = provider.current { Task { await submit(item) } }
                        return
                    }
                    if let action = provider.actions.first(where: { note == "reject" ? $0.isReject : $0.isApprove }) {
                        Task { await runAction(action) }
                    }
                }
            }
            #endif
        }
    }

    @ViewBuilder
    private func content(_ item: FinanceRequestModel?, kind: FinanceRequestKind, fg: Color) -> some View {
        if item == nil && provider.isLoadingDetail {
            CircularProgressIndicator(color: AppColors.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let item {
            CenteredRefreshIndicator(color: AppColors.primary, onRefresh: {
                await provider.fetchDetail(requestId, silent: true)
            }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        FinanceRequestSummaryCard(item: item, provider: provider)
                        Spacer().frame(height: 14)
                        FinanceRequestInfoCard(item: item)
                        if let billUrl = item.billUrl {
                            Spacer().frame(height: 14)
                            BillAttachmentTile(url: billUrl, accent: AppColors.primary)
                        }
                        if item.isDetail {
                            Spacer().frame(height: 20)
                            HStack(spacing: 0) {
                                Text("\(L10n.settlementDetails) (\(item.details.count))")
                                    .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: fg))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if item.isDraft {
                                    TextButtonView(
                                        foregroundColor: AppGlass.of(colorScheme).accentInk(AppColors.primary),
                                        padding: EdgeInsets.fromLTRB(12, 8, 16, 8),
                                        minWidth: 44,
                                        minHeight: 44,
                                        onPressed: provider.isBusy ? nil : { Task { await editDetail() } }
                                    ) {
                                        HStack(spacing: 0) {
                                            Icon(Icons.add_rounded, size: 18)
                                            Spacer().frame(width: 8)
                                            Text(L10n.settlementAddDetail).style(nil)
                                        }
                                    }
                                }
                            }
                            Spacer().frame(height: 6)
                            if item.details.isEmpty {
                                FinanceRequestNoDetails(isDraft: item.isDraft, accent: kind.accent)
                            } else {
                                ForEach(item.details) { detail in
                                    FinanceRequestDetailTile(
                                        detail: detail,
                                        accent: kind.accent,
                                        symbol: item.currencySymbol,
                                        category: provider.detailCategoryName(detail.categoryId) ?? detail.categoryName,
                                        editable: item.isDraft && !provider.isBusy,
                                        onEdit: { Task { await editDetail(detail) } },
                                        onDelete: { Task { await deleteDetail(detail) } }
                                    )
                                    Spacer().frame(height: 10)
                                }
                            }
                        }
                        if !item.timeline.isEmpty {
                            Spacer().frame(height: 20)
                            Text(L10n.financeRequestApprovals)
                                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: fg))
                            Spacer().frame(height: 8)
                            FinanceRequestApprovalTimeline(steps: item.timeline)
                        }
                    }
                    .padding(EdgeInsets.fromLTRB(16, 8, 16, 24 + (item.isDraft || (item.isRejected && !item.isCopied) || item.isInApproval ? safeBottom : 0)))
                }
                .scrollIndicators(.hidden)
            }
        } else {
            SettlementEmptyState(
                icon: Icons.cloud_off_rounded,
                title: provider.detailError ?? L10n.financeRequestDetailLoadFailed,
                color: kind.accent
            ) {
                TextButtonView(
                    foregroundColor: AppGlass.of(colorScheme).accentInk(AppColors.primary),
                    padding: EdgeInsets.fromLTRB(12, 8, 16, 8),
                    onPressed: { Task { await provider.fetchDetail(requestId) } }
                ) {
                    HStack(spacing: 0) {
                        Icon(Icons.refresh_rounded, size: 18)
                        Spacer().frame(width: 8)
                        Text(L10n.retry).style(nil)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func actionBar(_ item: FinanceRequestModel, isDark: Bool) -> some View {
        let busy = provider.isBusy
        let accent = AppColors.primary
        if item.isDraft {
            let available = max(0, screenSize.width - 42)
            barContainer(isDark: isDark) {
                FinanceRequestBarButton(
                    label: L10n.delete,
                    icon: Icons.delete_outline_rounded,
                    color: AppColors.error,
                    outlined: true,
                    onPressed: busy ? nil : { Task { await delete() } }
                )
                .frame(width: available / 3)
                Spacer().frame(width: 10)
                FinanceRequestBarButton(
                    label: L10n.settlementSubmit,
                    icon: Icons.send_rounded,
                    color: accent,
                    busy: busy,
                    onPressed: busy ? nil : { Task { await submit(item) } }
                )
                .frame(width: available * 2 / 3)
            }
        } else if item.isRejected && !item.isCopied {
            barContainer(isDark: isDark) {
                FinanceRequestBarButton(
                    label: L10n.settlementCopy,
                    icon: Icons.copy_all_rounded,
                    color: accent,
                    busy: busy,
                    onPressed: busy ? nil : { Task { await copy() } }
                )
                .frame(maxWidth: .infinity)
            }
        } else if item.isInApproval && !provider.actions.isEmpty {
            let sorted = provider.actions.sorted { ($0.isReject ? 0 : 1) < ($1.isReject ? 0 : 1) }
            barContainer(isDark: isDark) {
                ForEach(Array(sorted.enumerated()), id: \.element.actionId) { index, action in
                    if index > 0 { Spacer().frame(width: 10) }
                    FinanceRequestBarButton(
                        label: actionLabel(action),
                        icon: action.isReject ? Icons.close_rounded : Icons.check_rounded,
                        color: actionColor(action),
                        outlined: action.isReject,
                        busy: busy && !action.isReject,
                        onPressed: busy ? nil : { Task { await runAction(action) } }
                    )
                    .frame(maxWidth: .infinity)
                }
            }
        } else if item.isInApproval {
            HStack(spacing: 0) {
                Icon(Icons.hourglass_top_rounded, size: 18, color: Color(hex: 0xFFF57C00))
                Spacer().frame(width: 10)
                Text(L10n.settlementAwaitingApproval)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: Color(hex: 0xFFF57C00)))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xFFF57C00).withValues(alpha: isDark ? 0.18 : 0.1)))
            .padding(EdgeInsets.fromLTRB(16, 8, 16, 12))
        }
    }

    private func barContainer<Content: View>(isDark: Bool, @ViewBuilder content: () -> Content) -> some View {
        let row = HStack(spacing: 0) { content() }
        // Kaca di luar area aman: latar bilah diteruskan sampai tepi bawah layar.
        return row
            .padding(EdgeInsets.fromLTRB(16, 10, 16, 12))
            .frame(maxWidth: .infinity)
            .background(
                GlassSurface(borderRadius: .zero, fill: AppGlass.of(colorScheme).sheet, blur: 24, elevated: false) {
                    Color.clear
                }
                .ignoresSafeArea(.container, edges: .bottom)
            )
    }

    private func actionLabel(_ action: SettlementAction) -> String {
        if action.isApprove { return L10n.approvalApprove }
        if action.isReject { return L10n.approvalReject }
        return action.name
    }

    private func actionColor(_ action: SettlementAction) -> Color {
        if action.isReject { return AppColors.error }
        if action.isApprove { return AppGlass.of(colorScheme).solidFill(AppColors.success) }
        return AppColors.primary
    }

    private func toast(_ error: String?, _ success: String, _ mounted: () -> Bool) {
        guard mounted() else { return }
        CustomSnackbar.show(message: error ?? success, type: error == nil ? .success : .error)
    }

    private func askNote(title: String, message: String? = nil, confirm: String, color: Color) async -> String? {
        await Presenter.showDialog {
            FinanceRequestNoteDialog(title: title, message: message, confirm: confirm, color: color)
        } as? String
    }

    private func edit(_ item: FinanceRequestModel) async {
        let mounted = AppRouter.shared.mountedCheck()
        let saved = await AppRouter.shared.pushForResult(
            FinanceRequestFormScreen(existing: item).environment(provider),
            as: FinanceRequestFormResult.self
        )
        guard let saved, mounted() else { return }
        if let warning = saved.billWarning {
            CustomSnackbar.show(message: L10n.financeBillSavedWithWarning(warning), type: .warning, duration: 5)
        } else {
            toast(nil, L10n.financeRequestSaved, mounted)
        }
        await provider.fetchDetail(requestId, silent: true)
    }

    private func submit(_ item: FinanceRequestModel) async {
        if item.isDetail && item.details.isEmpty {
            CustomSnackbar.show(message: L10n.settlementSubmitNeedsDetail, type: .warning)
            return
        }
        let mounted = AppRouter.shared.mountedCheck()
        let note = await askNote(
            title: L10n.financeRequestSubmitTitle(provider.kind.title),
            message: L10n.settlementSubmitMessage,
            confirm: L10n.settlementSubmit,
            color: AppColors.primary
        )
        guard let note, mounted() else { return }
        toast(await provider.submit(requestId, remarks: note), L10n.financeRequestSubmitted, mounted)
    }

    private func delete() async {
        let mounted = AppRouter.shared.mountedCheck()
        let ok = await CustomAlertDialog.show(
            title: L10n.delete,
            message: L10n.financeRequestDeleteConfirm,
            confirmLabel: L10n.delete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        guard ok == true, mounted() else { return }
        let error = await provider.delete(requestId)
        guard mounted() else { return }
        toast(error, L10n.financeRequestDeleted, mounted)
        if error == nil {
            if let dialog = Presenter.topModal, dialog.isShown {
                dialog.pop()
            } else {
                AppRouter.shared.pop()
            }
        }
    }

    private func copy() async {
        let mounted = AppRouter.shared.mountedCheck()
        let (copied, error) = await provider.copy(requestId)
        guard mounted() else { return }
        toast(error, L10n.settlementCopied, mounted)
        if let copied {
            AppRouter.shared.replaceTop(FinanceRequestDetailScreen(requestId: copied.id).environment(provider))
        }
    }

    private func runAction(_ action: SettlementAction) async {
        let mounted = AppRouter.shared.mountedCheck()
        let note = await askNote(
            title: actionLabel(action),
            confirm: actionLabel(action),
            color: actionColor(action)
        )
        guard let note, mounted() else { return }
        toast(await provider.runAction(requestId, action: action, remarks: note), L10n.settlementActionDone, mounted)
    }

    private func editDetail(_ detail: SettlementDetailModel? = nil) async {
        let mounted = AppRouter.shared.mountedCheck()
        let saved = await showFinanceRequestDetailForm(provider, headerId: requestId, detail: detail)
        if saved == true && mounted() {
            CustomSnackbar.show(message: L10n.settlementDetailSaved, type: .success)
        }
    }

    private func deleteDetail(_ detail: SettlementDetailModel) async {
        let mounted = AppRouter.shared.mountedCheck()
        let ok = await CustomAlertDialog.show(
            title: L10n.delete,
            message: L10n.settlementDetailDeleteConfirm,
            confirmLabel: L10n.delete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        guard ok == true, mounted() else { return }
        toast(await provider.deleteDetail(headerId: requestId, detailId: detail.id), L10n.settlementDetailDeleted, mounted)
    }
}

private struct FinanceRequestNoteDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let message: String?
    let confirm: String
    let color: Color
    @State private var note = ""

    var body: some View {
        AlertDialogView(radius: 20) {
            Text(title).style(TextStyle(fontWeight: .w700))
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                if let message {
                    Text(message).style(color: AppGlass.of(colorScheme).ink2)
                    Spacer().frame(height: 14)
                }
                InputField(
                    text: $note,
                    decoration: InputDecoration(
                        labelText: L10n.settlementNote,
                        border: .outline(radius: 12, color: AppColors.grey400, width: 1)
                    ),
                    textCapitalization: .sentences,
                    maxLines: 4,
                    minLines: 1
                )
            }
        } actions: {
            TextButtonView(onPressed: { modal?.pop(nil) }) { Text(L10n.cancel).style(nil) }
            FinanceRequestDialogFilledButton(color: color, foregroundColor: AppGlass.labelOn(colorScheme, color)) {
                modal?.pop(note.trimmingCharacters(in: .whitespacesAndNewlines))
            } label: {
                Text(confirm).style(nil)
            }
        }
    }
}

private struct FinanceRequestDialogFilledButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let color: Color
    var foregroundColor: Color? = nil
    let onPressed: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        let fg = foregroundColor ?? MaterialScheme.of(colorScheme).onPrimary
        Button {
            onPressed()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
                .padding(.horizontal, 24)
                .frame(minWidth: 64, minHeight: 40)
                .background(Capsule().fill(color))
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: 20))
        .frame(minWidth: 48, minHeight: 48)
    }
}

private struct FinanceRequestToolbarIconButton: View {
    let icon: IconData
    let color: Color
    let tooltip: String
    let onPressed: (() -> Void)?

    var body: some View {
        MaterialTooltip(message: tooltip) {
            FinanceRequestToolbarIconButtonCore(icon: icon, color: color, onPressed: onPressed)
        }
    }
}

private struct FinanceRequestToolbarIconButtonCore: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tooltipGate) private var tooltipGate
    @Environment(\.iconColor) private var inheritedColor
    let icon: IconData
    let color: Color
    let onPressed: (() -> Void)?

    var body: some View {
        let overlay = inheritedColor ?? MaterialScheme.of(colorScheme).onSurfaceVariant
        Button {
            if tooltipGate?.consumeTap() == true { return }
            onPressed?()
        } label: {
            Icon(icon, size: 24, color: color)
                .padding(8)
                .frame(minWidth: 48, minHeight: 48)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: overlay, radius: 24))
        .disabled(onPressed == nil)
    }
}

private struct FinanceRequestBarButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let icon: IconData
    let color: Color
    var outlined = false
    var busy = false
    let onPressed: (() -> Void)?

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let outlinedForeground = AppGlass.of(colorScheme).textInk(color)
        let filledForeground = AppGlass.labelOn(colorScheme, color) ?? scheme.onPrimary
        let fg: Color = outlined
            ? (enabled ? outlinedForeground : scheme.onSurface.withValues(alpha: 0.38))
            : (enabled ? filledForeground : .white)
        Button {
            onPressed?()
        } label: {
            Group {
                if busy {
                    CircularProgressIndicator(color: outlined ? color : .white, strokeWidth: 2.2, size: 20)
                } else {
                    HStack(spacing: 0) {
                        Icon(icon, size: 18, color: fg)
                        Spacer().frame(width: 6)
                        Text(label)
                            .style(TextStyle.labelLarge.copyWith(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                            .lineLimit(1)
                    }
                }
            }
            // Isi samping 8 (bukan 24 bawaan Material): label tombol sempit ("Hapus", lebar 1 dari 3)
            // tidak lagi terpotong di layar sempit; di layar lebar tampilan sama (label di tengah).
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 48, maxHeight: 48)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(outlined ? Color.clear : (enabled ? color : color.withValues(alpha: 0.55)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(outlined ? color.withValues(alpha: 0.5) : .clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: outlined ? outlinedForeground : filledForeground, radius: 12))
        .disabled(!enabled)
    }
}

private struct FinanceRequestSummaryCard: View {
    let item: FinanceRequestModel
    let provider: FinanceRequestViewModel

    var body: some View {
        let kind = item.kind
        let amount = item.isDetail && !item.details.isEmpty ? provider.detailsTotal : item.price

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(L10n.settlementCreatedOn(settlementDate(item.createdAt)))
                    .style(TextStyle(fontSize: AppFontSize.small, color: Color.white))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if item.isUrgent {
                    Text(L10n.financeRequestUrgencyUrgent)
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: .white))
                        .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
                        .background(RoundedRectangle(cornerRadius: 20).fill(AppColors.error.withValues(alpha: 0.9)))
                    Spacer().frame(width: 6)
                }
                Text(settlementStatusLabel(item.status))
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: .white))
                    .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
                    .background(RoundedRectangle(cornerRadius: 20).fill(Color.black.withValues(alpha: 0.18)))
            }
            Spacer().frame(height: 12)
            Text(item.displayTitle)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: Color.white))
                .lineLimit(2)
            Spacer().frame(height: 4)
            Text(financeMoney(amount, symbol: item.currencySymbol))
                .style(TextStyle(fontSize: AppFontSize.hero, fontWeight: .w800, color: .white))
            if item.copyReff != nil {
                Spacer().frame(height: 10)
                Text(L10n.financeRequestCopiedFrom)
                    .style(TextStyle(fontSize: AppFontSize.small, color: Color.white))
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 16, 16, 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [AppGlass.onLightGlass(kind.accent, maxLuminance: 0.18), AppGlass.onLightGlass(kind.accentDark, maxLuminance: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .boxShadow([BoxShadow(color: kind.accent.withValues(alpha: 0.25), blurRadius: 18, offset: .offset(0, 8))])
        )
    }
}

private struct FinanceRequestInfoRow: Identifiable {
    let id: Int
    let icon: IconData
    let label: String
    let value: String
}

private struct FinanceRequestInfoCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: FinanceRequestModel

    var body: some View {
        let isDark = colorScheme == .dark
        let rows = buildRows()

        GlassSurface(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6), borderRadius: .circular(14)) {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                if row.id > 0 {
                    FDivider(height: 1, color: AppGlass.of(colorScheme).sep)
                }
                HStack(alignment: .top, spacing: 0) {
                    Icon(row.icon, size: 18, color: AppGlass.of(colorScheme).accentInk(item.kind.accent))
                    Spacer().frame(width: 10)
                    Text(row.label)
                        .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white54 : AppColors.textSecondary))
                        .frame(width: 120, alignment: .leading)
                    Spacer().frame(width: 8)
                    Text(row.value)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 10)
            }
        }
        }
    }

    private func buildRows() -> [FinanceRequestInfoRow] {
        var rows: [(IconData, String, String)] = []
        if let categoryName = item.categoryName, !categoryName.isEmpty {
            rows.append((Icons.category_rounded, L10n.settlementDetailCategory, categoryName))
        }
        rows.append((Icons.event_rounded, L10n.financeRequestPurchaseDate, settlementDate(item.purchaseDate)))
        if let purchaseFrom = item.purchaseFrom, !purchaseFrom.isEmpty {
            rows.append((Icons.storefront_rounded, L10n.financeRequestPurchaseFromLabel, purchaseFrom))
        }
        if let clientId = item.clientId {
            rows.append((Icons.business_rounded, L10n.financeRequestClient, item.clientName ?? "#\(clientId)"))
        }
        if let projectId = item.projectId {
            rows.append((Icons.folder_special_rounded, L10n.project, item.projectName ?? "#\(projectId)"))
        }
        rows.append((
            Icons.account_balance_wallet_rounded,
            L10n.financeRequestPaymentType,
            item.isTransfer ? L10n.financeRequestPaymentTransfer : L10n.financeRequestPaymentCash
        ))
        if item.isTransfer, let payee = item.payee, !payee.isEmpty {
            rows.append((Icons.person_outline_rounded, L10n.financeRequestPayee, payee))
        }
        if item.isTransfer && (!(item.bankName ?? "").isEmpty || !(item.bankAccount ?? "").isEmpty) {
            rows.append((
                Icons.account_balance_rounded,
                L10n.financeRequestBankName,
                [item.bankName, item.bankAccount].compactMap { v in (v ?? "").isEmpty ? nil : v }.joined(separator: " · ")
            ))
        }
        if let requesterName = item.requesterName, !requesterName.isEmpty {
            rows.append((Icons.badge_outlined, L10n.financeRequestRequester, requesterName))
        }
        if let description = item.description, !description.isEmpty {
            rows.append((Icons.notes_rounded, L10n.financeRequestNotesLabel, description))
        }
        return rows.enumerated().map { index, row in
            FinanceRequestInfoRow(id: index, icon: row.0, label: row.1, value: row.2)
        }
    }
}

private struct FinanceRequestApprovalTimeline: View {
    @Environment(\.colorScheme) private var colorScheme
    let steps: [FinanceApprovalStep]

    var body: some View {
        let isDark = colorScheme == .dark
        let sorted = steps.sorted { $0.stateId < $1.stateId }
        GlassSurface(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6), borderRadius: .circular(14)) {
        VStack(spacing: 0) {
            ForEach(Array(sorted.enumerated()), id: \.offset) { index, step in
                if index > 0 {
                    FDivider(height: 1, color: AppGlass.of(colorScheme).sep)
                }
                HStack(alignment: .top, spacing: 0) {
                    Icon(
                        step.isApproved
                            ? Icons.check_circle_rounded
                            : step.isRejected
                                ? Icons.cancel_rounded
                                : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: step.isApproved
                            ? AppColors.success
                            : step.isRejected
                                ? AppColors.error
                                : (isDark ? Colors.white38 : AppColors.textDisabled)
                    )
                    Spacer().frame(width: 10)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(step.userName ?? "—")
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                fontWeight: .w600,
                                color: isDark ? .white : AppColors.textPrimary
                            ))
                        Spacer().frame(height: 2)
                        Text(statusLine(step))
                            .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white54 : AppColors.textSecondary))
                        if let remarks = step.remarks, !remarks.isEmpty {
                            Spacer().frame(height: 4)
                            Text(remarks)
                                .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white70 : AppColors.textPrimary))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 10)
            }
        }
        }
    }

    private func statusLine(_ step: FinanceApprovalStep) -> String {
        var parts: [String] = []
        if let stateName = step.stateName, !stateName.isEmpty { parts.append(stateName) }
        parts.append(
            step.isApproved
                ? settlementStatusLabel("approved")
                : step.isRejected
                    ? settlementStatusLabel("rejected")
                    : L10n.financeRequestApprovalPending
        )
        if step.approvalDate != nil { parts.append(settlementDate(step.approvalDate)) }
        return parts.joined(separator: " · ")
    }
}

private struct FinanceRequestNoDetails: View {
    @Environment(\.colorScheme) private var colorScheme
    let isDraft: Bool
    let accent: Color

    var body: some View {
        let isDark = colorScheme == .dark
        GlassSurface(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20), borderRadius: .circular(14)) {
        VStack(spacing: 0) {
            Icon(Icons.receipt_long_rounded, size: 28, color: accent.withValues(alpha: 0.8))
            Spacer().frame(height: 8)
            Text(L10n.settlementNoDetails)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
            if isDraft {
                Spacer().frame(height: 4)
                Text(L10n.financeRequestAmountFromDetails)
                    .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white54 : AppColors.textSecondary))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        }
    }
}

private struct FinanceRequestDetailTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let detail: SettlementDetailModel
    let accent: Color
    let symbol: String?
    let category: String?
    let editable: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        var parts: [String] = []
        if let category, !category.isEmpty { parts.append(category) }
        parts.append(settlementDate(detail.estdate))
        let subtitle = parts.joined(separator: " · ")
        // Susunan dua baris yang sama dengan ubin rincian Settlement (tombol 48pt di sudut kanan bawah).
        return GlassSurface(
            padding: editable ? EdgeInsets.fromLTRB(14, 12, 0, 0) : EdgeInsets.fromLTRB(14, 12, 14, 12),
            borderRadius: .circular(14),
            onTap: editable ? onEdit : nil
        ) {
            ZStack(alignment: .bottomTrailing) {
                HStack(spacing: 0) {
                    Icon(Icons.receipt_long_rounded, size: 18, color: AppGlass.of(isDark ? .dark : .light).accentInk(accent))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(accent.withValues(alpha: isDark ? 0.2 : 0.1)))
                    Spacer().frame(width: 12)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: 0) {
                            Text(detail.remarks)
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: fg))
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer().frame(width: 8)
                            Text(financeMoney(detail.amount, symbol: symbol))
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        Spacer().frame(height: editable ? 6 : 3)
                        Text(subtitle)
                            .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                            .lineLimit(1)
                            .padding(.trailing, editable ? 48 - 14 : 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.trailing, editable ? 14 : 0)
                .padding(.bottom, editable ? 14 : 0)
                if editable {
                    IconButtonView(icon: Icons.delete_outline_rounded, size: 20, color: AppGlass.of(colorScheme).accentInk(AppColors.error), tooltip: L10n.delete, onPressed: onDelete)
                        .frame(width: 48, height: 48)
                }
            }
        }
    }
}
