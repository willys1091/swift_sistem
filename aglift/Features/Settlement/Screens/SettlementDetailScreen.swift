import SwiftUI

struct SettlementDetailScreen: View {
    @Environment(SettlementViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom
    let settlementId: Int

    private var settlement: SettlementModel? {
        provider.current?.id == settlementId ? provider.current : nil
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: {
                        Text(settlement?.code ?? L10n.financeSettlement)
                            .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: fg))
                            .lineLimit(1)
                    },
                    leading: {
                        IconButtonView(icon: Icons.arrow_back_ios_new_rounded, size: 20, color: fg, tooltip: L10n.back) {
                            AppRouter.shared.pop()
                        }
                    }
                )
            },
            body: { content(isDark: isDark, fg: fg) },
            bottomNavigationBar: {
                if let settlement {
                    actionBar(settlement, isDark: isDark)
                }
            }
        )
        .task { await provider.fetchDetail(settlementId) }
        #if DEBUG
        .onAppear {
            if let note = DebugLaunch.consume("AGLIFT_NOTE_DIALOG") {
                DebugLaunch.after(4.0) {
                    if note == "submit" {
                        Task { await submit() }
                        return
                    }
                    if let action = provider.actions.first(where: { note == "reject" ? $0.isReject : $0.isApprove }) {
                        Task { await runAction(action) }
                    }
                }
            }
        }
        #endif
    }

    @ViewBuilder
    private func content(isDark: Bool, fg: Color) -> some View {
        if settlement == nil && provider.isLoadingDetail {
            CircularProgressIndicator(color: AppColors.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let settlement {
            CenteredRefreshIndicator(onRefresh: {
                await provider.fetchDetail(settlementId, silent: true)
            }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        SettlementSummaryCard(settlement: settlement)
                        if let advance = provider.advance {
                            Spacer().frame(height: 14)
                            SettlementAdvanceCard(advance: advance)
                        }
                        Spacer().frame(height: 20)
                        HStack(spacing: 0) {
                            Text("\(L10n.settlementDetails) (\(provider.details.count))")
                                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: fg))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if settlement.isDraft {
                                TextButtonView(
                                    foregroundColor: AppGlass.of(colorScheme).accentInk(AppColors.primary),
                                    minWidth: 44,
                                    minHeight: 44,
                                    onPressed: provider.isBusy ? nil : { Task { await editDetail(nil) } }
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
                        if provider.details.isEmpty {
                            SettlementNoDetails(isDraft: settlement.isDraft)
                        } else {
                            ForEach(provider.details) { detail in
                                SettlementDetailTile(
                                    detail: detail,
                                    category: provider.categoryName(detail.categoryId) ?? detail.categoryName,
                                    editable: settlement.isDraft && !provider.isBusy,
                                    onEdit: { Task { await editDetail(detail) } },
                                    onDelete: { Task { await deleteDetail(detail) } },
                                    onOpenBill: openBillAction(detail)
                                )
                                .padding(.bottom, 10)
                            }
                        }
                    }
                    .padding(EdgeInsets.fromLTRB(16, 8, 16, 24 + (settlement.isDraft || (settlement.isRejected && !settlement.isCopied) || settlement.isInApproval ? safeBottom : 0)))
                }
                .scrollIndicators(.hidden)
            }
        } else {
            SettlementEmptyState(icon: Icons.cloud_off_rounded, title: provider.detailError ?? L10n.settlementDetailLoadFailed) {
                SettlementRetryButton { Task { await provider.fetchDetail(settlementId) } }
            }
        }
    }

    @ViewBuilder
    private func actionBar(_ settlement: SettlementModel, isDark: Bool) -> some View {
        let busy = provider.isBusy
        if settlement.isDraft {
            let available = max(0, screenSize.width - 42)
            barContainer(isDark: isDark) {
                SettlementBarButton(label: L10n.delete, icon: Icons.delete_outline_rounded, color: AppColors.error, outlined: true,
                                    onPressed: busy ? nil : { Task { await delete() } })
                    .frame(width: available / 3)
                Spacer().frame(width: 10)
                SettlementBarButton(label: L10n.settlementSubmit, icon: Icons.send_rounded, color: AppColors.primary, busy: busy,
                                    onPressed: busy ? nil : { Task { await submit() } })
                    .frame(width: available * 2 / 3)
            }
        } else if settlement.isRejected && !settlement.isCopied {
            barContainer(isDark: isDark) {
                SettlementBarButton(label: L10n.settlementCopy, icon: Icons.copy_all_rounded, color: AppColors.primary, busy: busy,
                                    onPressed: busy ? nil : { Task { await copy() } })
                    .frame(maxWidth: .infinity)
            }
        } else if settlement.isInApproval && !provider.actions.isEmpty {
            let sorted = provider.actions.sorted { ($0.isReject ? 0 : 1) < ($1.isReject ? 0 : 1) }
            barContainer(isDark: isDark) {
                ForEach(Array(sorted.enumerated()), id: \.element.actionId) { index, action in
                    if index > 0 { Spacer().frame(width: 10) }
                    SettlementBarButton(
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
        } else if settlement.isInApproval {
            HStack(spacing: 0) {
                Icon(Icons.hourglass_top_rounded, size: 18, color: kSettlementAdvanceColor)
                Spacer().frame(width: 10)
                Text(L10n.settlementAwaitingApproval)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: kSettlementAdvanceColor))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
            .background(RoundedRectangle(cornerRadius: 12).fill(kSettlementAdvanceColor.withValues(alpha: isDark ? 0.18 : 0.1)))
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

    private func toast(_ error: String?, _ success: String) {
        CustomSnackbar.show(message: error ?? success, type: error == nil ? .success : .error)
    }

    private func askNote(title: String, message: String? = nil, confirm: String, color: Color) async -> String? {
        await Presenter.showDialog {
            SettlementNoteDialog(title: title, message: message, confirm: confirm, color: color)
        } as? String
    }

    private func submit() async {
        if provider.details.isEmpty {
            CustomSnackbar.show(message: L10n.settlementSubmitNeedsDetail, type: .warning)
            return
        }
        guard let note = await askNote(
            title: L10n.settlementSubmitTitle,
            message: L10n.settlementSubmitMessage,
            confirm: L10n.settlementSubmit,
            color: AppColors.primary
        ) else { return }
        toast(await provider.submit(settlementId, remarks: note), L10n.settlementSubmitted)
    }

    private func delete() async {
        let ok = await CustomAlertDialog.show(
            title: L10n.delete,
            message: L10n.settlementDeleteConfirm,
            confirmLabel: L10n.delete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        guard ok == true else { return }
        let error = await provider.delete(settlementId)
        toast(error, L10n.settlementDeleted)
        if error == nil { AppRouter.shared.pop() }
    }

    private func copy() async {
        let (copied, error) = await provider.copy(settlementId)
        toast(error, L10n.settlementCopied)
        if let copied {
            AppRouter.shared.replaceTop(SettlementDetailScreen(settlementId: copied.id))
        }
    }

    private func runAction(_ action: SettlementAction) async {
        guard let note = await askNote(title: actionLabel(action), confirm: actionLabel(action), color: actionColor(action)) else { return }
        toast(await provider.runAction(settlementId, action: action, remarks: note), L10n.settlementActionDone)
    }

    private func editDetail(_ detail: SettlementDetailModel?) async {
        guard let saved = await showSettlementDetailForm(settlementId: settlementId, detail: detail) else { return }
        if let warning = saved.billWarning {
            CustomSnackbar.show(message: L10n.financeBillSavedWithWarning(warning), type: .warning, duration: 5)
        } else {
            CustomSnackbar.show(message: L10n.settlementDetailSaved, type: .success)
        }
    }

    private func openBillAction(_ detail: SettlementDetailModel) -> (() -> Void)? {
        guard let url = detail.billUrl else { return nil }
        return { Task { await openBillUrl(url) } }
    }

    private func deleteDetail(_ detail: SettlementDetailModel) async {
        let ok = await CustomAlertDialog.show(
            title: L10n.delete,
            message: L10n.settlementDetailDeleteConfirm,
            confirmLabel: L10n.delete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        guard ok == true else { return }
        toast(await provider.deleteDetail(settlementId: settlementId, detailId: detail.id), L10n.settlementDetailDeleted)
    }
}

private struct SettlementNoteDialog: View {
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
            ElevatedButtonView(
                backgroundColor: color,
                foregroundColor: AppGlass.labelOn(colorScheme, color) ?? MaterialScheme.of(colorScheme).onPrimary,
                minHeight: 40,
                fullWidth: false,
                elevation: 0,
                onPressed: { modal?.pop(note.trimmingCharacters(in: .whitespacesAndNewlines)) }
            ) {
                Text(confirm).style(TextStyle.labelLarge)
            }
        }
    }
}

private struct SettlementBarButton: View {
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
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                            .lineLimit(1)
                    }
                }
            }
            // Isi samping 8, sama dengan tombol bilah di rincian pengajuan (lihat FinanceRequestBarButton).
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(outlined ? Color.clear : (onPressed == nil ? color.withValues(alpha: 0.55) : color))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(outlined ? color.withValues(alpha: 0.5) : .clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: outlined ? outlinedForeground : filledForeground, radius: 12))
        .disabled(onPressed == nil)
    }
}

private struct SettlementSummaryCard: View {
    @Environment(SettlementViewModel.self) private var provider
    let settlement: SettlementModel

    var body: some View {
        let actual = provider.details.isEmpty ? settlement.price : provider.detailsTotal
        let advance = provider.advance?.price
        let diff = advance.map { $0 - actual }
        let diffLabel: String?
        let diffColor: Color
        switch diff {
        case nil:
            diffLabel = nil
            diffColor = .white
        case let d? where d > 0:
            diffLabel = L10n.settlementRefund
            diffColor = Color(hex: 0xFFB9F6CA)
        case let d? where d < 0:
            diffLabel = L10n.settlementShortfall
            diffColor = Color(hex: 0xFFFFECB3)
        default:
            diffLabel = L10n.settlementBalanced
            diffColor = .white
        }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(L10n.settlementCreatedOn(settlementDate(settlement.createdAt)))
                    .style(TextStyle(fontSize: AppFontSize.small, color: Color.white))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(settlementStatusLabel(settlement.status))
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: .white))
                    .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
                    .background(RoundedRectangle(cornerRadius: 20).fill(Color.black.withValues(alpha: 0.18)))
            }
            Spacer().frame(height: 12)
            Text(L10n.settlementActualAmount)
                .style(TextStyle(fontSize: AppFontSize.small, color: Color.white))
            Spacer().frame(height: 2)
            Text(settlementMoney(actual))
                .style(TextStyle(fontSize: AppFontSize.hero, fontWeight: .w800, color: .white))
            if let advance, let diff, let diffLabel {
                Spacer().frame(height: 14)
                Rectangle().fill(Color.white.withValues(alpha: 0.18)).frame(height: 1)
                Spacer().frame(height: 12)
                SettlementSummaryRow(label: L10n.settlementAdvanceAmount, value: settlementMoney(advance))
                Spacer().frame(height: 6)
                // Pita gelap di belakang baris selisih: hijau/jingga muda di atas biru kartu hanya 3,1–3,7:1
                // dan putih pun tidak mencapai 4,5:1 di sisi kiri gradien; dengan pita ini ≥ 4,7:1.
                SettlementSummaryRow(label: diffLabel, value: settlementMoney(abs(diff)), color: diffColor, bold: true)
            }
            if settlement.copyReff != nil {
                Spacer().frame(height: 10)
                Text(L10n.settlementCopiedFrom)
                    .style(TextStyle(fontSize: AppFontSize.small, color: Color.white))
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 16, 16, 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [Color(hex: 0xFF0270B3), kSettlementAccentDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                .boxShadow([BoxShadow(color: kSettlementAccent.withValues(alpha: 0.25), blurRadius: 18, offset: .offset(0, 8))])
        )
    }
}

private struct SettlementSummaryRow: View {
    let label: String
    let value: String
    var color: Color = .white
    var bold = false

    var body: some View {
        HStack(spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, color: color))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: bold ? .w800 : .w600, color: color))
        }
    }
}

private struct SettlementAdvanceCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let advance: SettlementAdvance

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        GlassSurface(padding: .all(14), borderRadius: .circular(14)) {
        HStack(alignment: .top, spacing: 0) {
            Icon(Icons.payments_rounded, size: 21, color: kSettlementAdvanceColor)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 12).fill(kSettlementAdvanceColor.withValues(alpha: isDark ? 0.22 : 0.12)))
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.settlementAdvance.uppercased())
                    .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: muted, letterSpacing: 0.8))
                Spacer().frame(height: 2)
                Text(advance.itemName.isEmpty ? advance.code : advance.itemName)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                Spacer().frame(height: 2)
                Text("\(advance.code) · \(settlementDate(advance.purchaseDate))")
                    .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                if let description = advance.description, !description.isEmpty {
                    Spacer().frame(height: 6)
                    Text(description)
                        .style(TextStyle(fontSize: AppFontSize.small, color: muted, height: 1.35))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        }
    }
}

private struct SettlementNoDetails: View {
    @Environment(\.colorScheme) private var colorScheme
    let isDraft: Bool

    var body: some View {
        let isDark = colorScheme == .dark
        GlassSurface(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20), borderRadius: .circular(14)) {
        VStack(spacing: 0) {
            Icon(Icons.receipt_long_rounded, size: 28, color: kSettlementAccent.withValues(alpha: 0.8))
            Spacer().frame(height: 8)
            Text(L10n.settlementNoDetails)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
            if isDraft {
                Spacer().frame(height: 4)
                Text(L10n.settlementNoDetailsHint)
                    .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white54 : AppColors.textSecondary))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        }
    }
}

private struct SettlementDetailTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let detail: SettlementDetailModel
    let category: String?
    let editable: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void
    var onOpenBill: (() -> Void)? = nil

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        let subtitle = [category ?? "", settlementDate(detail.estdate)].filter { !$0.isEmpty }.joined(separator: " · ")
        let onTap: (() -> Void)? = editable ? onEdit : onOpenBill
        let glass = AppGlass.of(colorScheme)
        let actionCount = (onOpenBill != nil ? 1 : 0) + (editable ? 1 : 0)
        let hasActions = actionCount > 0
        // Dua baris: judul + nominal, lalu kategori · tanggal + tombol. Tombol 48pt menempel di sudut
        // kanan bawah ubin supaya area sentuhnya memakai padding ubin, bukan menambah tinggi.
        GlassSurface(
            padding: hasActions ? EdgeInsets.fromLTRB(14, 12, 0, 0) : EdgeInsets.fromLTRB(14, 12, 14, 12),
            borderRadius: .circular(14),
            onTap: onTap
        ) {
            ZStack(alignment: .bottomTrailing) {
                HStack(spacing: 0) {
                    Icon(Icons.receipt_long_rounded, size: 18, color: glass.accentInk(kSettlementAccent))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(kSettlementAccent.withValues(alpha: isDark ? 0.2 : 0.1)))
                    Spacer().frame(width: 12)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: 0) {
                            Text(detail.remarks)
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: fg))
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer().frame(width: 8)
                            Text(settlementMoney(detail.amount))
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        Spacer().frame(height: hasActions ? 6 : 4)
                        Text(subtitle)
                            .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                            .lineLimit(1)
                            .padding(.trailing, hasActions ? CGFloat(actionCount) * 48 - 14 : 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.trailing, hasActions ? 14 : 0)
                .padding(.bottom, hasActions ? 14 : 0)
                if hasActions {
                    HStack(spacing: 0) {
                        if let onOpenBill {
                            IconButtonView(icon: Icons.attach_file_rounded, size: 20, color: glass.accentInk(AppColors.primary), tooltip: L10n.financeBillOpen, onPressed: onOpenBill)
                                .frame(width: 48, height: 48)
                        }
                        if editable {
                            IconButtonView(icon: Icons.delete_outline_rounded, size: 20, color: glass.accentInk(AppColors.error), tooltip: L10n.delete, onPressed: onDelete)
                                .frame(width: 48, height: 48)
                        }
                    }
                }
            }
        }
    }
}
