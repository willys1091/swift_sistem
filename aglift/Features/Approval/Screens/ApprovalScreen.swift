import SwiftUI

func canOpenApprovalDocument(_ item: ApprovalModel) -> Bool {
    item.documentId != nil &&
        (item.module == "settlement" || FinanceRequestKind.fromModule(item.module) != nil)
}

@MainActor
func openApprovalDocument(_ item: ApprovalModel, mounted: @escaping () -> Bool = { true }) {
    guard let id = item.documentId else { return }
    let kind = FinanceRequestKind.fromModule(item.module)
    let module = item.module
    let provider = AppDependencies.shared.approval
    if module != "settlement" && kind == nil { return }
    Task {
        if module == "settlement" {
            await AppRouter.shared.pushForResult(SettlementDetailScreen(settlementId: id))
        } else if let kind {
            await openFinanceRequestDetail(kind, id: id)
        }
        if mounted() { await provider.fetchApprovals() }
    }
}

struct ApprovalScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(ApprovalViewModel.self) private var provider
    @State private var page: Int? = 0
    @State private var progress: CGFloat = 0
    @State private var didInit = false
    @State private var life = ScreenLife()

    private var showsPager: Bool {
        !provider.isLoading && !(provider.errorMessage != nil && provider.approvals.isEmpty)
    }

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(spacing: 0) {
            header(isDark: isDark)
            FDivider(height: 1)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: .bottom)
        }
        .task {
            if didInit { return }
            didInit = true
            await provider.fetchApprovals()
        }
        .onAppear { life.mounted = true }
        .onDisappear { if AppRouter.shared.path.isEmpty { life.mounted = false } }
        #if DEBUG
        .onAppear {
            if let tab = DebugLaunch.consumeInt("AGLIFT_APPROVAL_TAB") {
                DebugLaunch.after(1.5) { selectTab(tab) }
            }
            if debugEnvFlag("AGLIFT_APPROVAL_REJECT") {
                DebugLaunch.after(2.0) { Task { _ = await showRejectDialog() } }
            }
        }
        #endif
    }

    private func header(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L10n.approvalTitle)
                .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w800, color: isDark ? Colors.white : AppColors.textPrimary))
                .padding(.horizontal, 4)
            Spacer().frame(height: 4)
            Text(L10n.approvalSubtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .padding(.horizontal, 4)
            Spacer().frame(height: 14)
            // Tab bar segmented; 40 + 8.5 = tinggi baris tab sebelumnya.
            SegmentedTabBar(
                count: 2,
                tabValue: progress,
                padding: EdgeInsets.fromLTRB(0, 0, 0, 8.5),
                onTap: selectTab
            ) { index in
                if index == 0 {
                    HStack(spacing: 0) {
                        Text(L10n.approvalPending).style(nil)
                        if provider.pendingCount > 0 {
                            Spacer().frame(width: 6)
                            Text("\(provider.pendingCount)")
                                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: Colors.white))
                                .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 1))
                                .background(RoundedRectangle(cornerRadius: 8).fill(AppColors.primary))
                        }
                    }
                } else {
                    Text(L10n.approvalHistory).style(nil)
                }
            }
        }
        // 16 = margin jalur tab; judul dan subjudul tetap di 20 (16 + 4).
        .padding(.horizontal, 16)
        .frame(maxWidth: 800, alignment: .leading)
        .frame(maxWidth: .infinity)
        .padding(EdgeInsets.fromLTRB(0, 16, 0, 0))
    }

    private func selectTab(_ index: Int) {
        withAnimation(.flutterEase(0.3)) {
            page = index
            if !showsPager {
                progress = CGFloat(index)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if provider.isLoading {
            CircularProgressIndicator(color: AppColors.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if provider.errorMessage != nil, provider.approvals.isEmpty {
            ApprovalErrorState(message: provider.errorStatusCode == 404 ? L10n.approvalUnavailable : L10n.approvalLoadFailed) {
                Task { await provider.fetchApprovals() }
            }
        } else {
            ApprovalTabPager(count: 2, page: $page, progress: $progress) { index in
                if index == 0 {
                    ApprovalList(
                        items: provider.pendingApprovals,
                        emptyMessage: L10n.approvalNoPending,
                        emptyIcon: Icons.check_circle_outline_rounded,
                        showActions: true,
                        onApprove: { id in Task { await handleApprove(id) } },
                        onReject: { id in Task { await handleReject(id) } }
                    )
                } else {
                    ApprovalList(
                        items: provider.approvals.filter { !$0.isPending },
                        emptyMessage: L10n.approvalNoHistory,
                        emptyIcon: Icons.history_rounded,
                        showActions: false
                    )
                }
            }
        }
    }

    private func handleApprove(_ id: Int) async {
        let ok = await provider.approve(id)
        guard life.mounted else { return }
        if ok {
            CustomSnackbar.show(message: L10n.approvalApproved, type: .success)
        } else {
            CustomSnackbar.show(message: L10n.approvalApproveFailed, type: .error)
        }
    }

    private func handleReject(_ id: Int) async {
        guard let reason = await showRejectDialog(), life.mounted else { return }

        let ok = await provider.reject(id, reason: reason.isEmpty ? nil : reason)
        guard life.mounted else { return }
        if ok {
            CustomSnackbar.show(message: L10n.approvalRejected, type: .success)
        } else {
            CustomSnackbar.show(message: L10n.approvalRejectFailed, type: .error)
        }
    }

    private func showRejectDialog() async -> String? {
        await Presenter.showDialog {
            ApprovalRejectDialog()
        } as? String
    }
}

private struct ApprovalRejectDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var text = ""

    var body: some View {
        AlertDialogView(radius: 16) {
            Text(L10n.approvalRejectTitle)
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700))
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.approvalRejectReasonLabel)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                Spacer().frame(height: 8)
                InputField(
                    text: $text,
                    decoration: InputDecoration(
                        hintText: L10n.approvalRejectReasonHint,
                        border: .outline(radius: 10)
                    ),
                    maxLines: 3
                )
            }
        } actions: {
            TextButtonView(onPressed: { modal?.pop() }) {
                Text(L10n.cancel).style(nil)
            }
            .frame(minHeight: 48)
            ApprovalFilledButton(
                backgroundColor: AppColors.error,
                foregroundColor: AppGlass.labelOn(colorScheme, AppColors.error),
                padding: EdgeInsets.symmetric(horizontal: 24),
                onPressed: { modal?.pop(text) }
            ) {
                Text(L10n.approvalReject).style(nil)
            }
        }
    }
}

private struct ApprovalList: View {
    @Environment(ApprovalViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom
    let items: [ApprovalModel]
    let emptyMessage: String
    let emptyIcon: IconData
    let showActions: Bool
    var onApprove: ((Int) -> Void)? = nil
    var onReject: ((Int) -> Void)? = nil

    var body: some View {
        if items.isEmpty {
            VStack(spacing: 0) {
                Icon(emptyIcon, size: 56, color: AppColors.textDisabled)
                Spacer().frame(height: 12)
                Text(emptyMessage)
                    .style(TextStyle(color: AppGlass.of(colorScheme).ink2))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let isTablet = screenSize.width >= 600
            let hPad: CGFloat = isTablet ? 24 : 16

            CenteredRefreshIndicator(onRefresh: {
                let provider = provider
                await Task { await provider.fetchApprovals() }.value
            }) {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items.indices, id: \.self) { i in
                            if i > 0 {
                                Spacer().frame(height: 10)
                            }
                            ApprovalCard(
                                item: items[i],
                                showActions: showActions,
                                onApprove: onApprove,
                                onReject: onReject
                            )
                        }
                    }
                    .padding(EdgeInsets.fromLTRB(hPad, 16, hPad, safeBottom + 80))
                }
                .scrollBounceBehavior(.always)
            }
        }
    }
}

private struct ApprovalCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(ApprovalViewModel.self) private var provider
    let item: ApprovalModel
    let showActions: Bool
    var onApprove: ((Int) -> Void)? = nil
    var onReject: ((Int) -> Void)? = nil
    @State private var life = ScreenLife()

    var body: some View {
        let isDark = colorScheme == .dark
        let glass = AppGlass.of(colorScheme)
        let openable = canOpenApprovalDocument(item)
        let life = life

        GlassSurface(borderRadius: .circular(14)) {
            InkWell(radius: 14, onTap: openable ? { openApprovalDocument(item, mounted: { life.mounted }) } : nil) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        ApprovalModuleBadge(module: item.module, label: item.moduleLabel)
                        Spacer(minLength: 0)
                        Text(AppDateFormatter.relativeTime(item.requestedAt))
                            .style(TextStyle(fontSize: AppFontSize.caption, color: glass.ink2))
                        if !item.isPending {
                            Spacer().frame(width: 8)
                            ApprovalStatusBadge(status: item.status)
                        }
                    }
                    Spacer().frame(height: 10)

                    Text(item.title)
                        .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w600, color: isDark ? Colors.white : AppColors.textPrimary))

                    if let description = item.description, !description.isEmpty {
                        Spacer().frame(height: 4)
                        Text(description)
                            .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2))
                            .lineLimit(2)
                            .truncationMode(.tail)
                    }
                    Spacer().frame(height: 10)

                    HStack(spacing: 0) {
                        requesterAvatar
                        Spacer().frame(width: 6)
                        Text(item.requestedByName)
                            .style(TextStyle(fontSize: AppFontSize.small, color: glass.ink2))
                    }

                    if showActions {
                        Spacer().frame(height: 12)
                        FDivider(height: 1)
                        Spacer().frame(height: 10)
                        HStack(spacing: 0) {
                            ApprovalOutlinedButton(
                                foregroundColor: glass.textInk(AppColors.error),
                                borderColor: AppColors.error.withValues(alpha: 0.5),
                                onPressed: { onReject?(item.id) }
                            ) {
                                Text(L10n.approvalReject)
                                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
                            }
                            .frame(maxWidth: .infinity)
                            Spacer().frame(width: 10)
                            ApprovalFilledButton(
                                backgroundColor: glass.solidFill(AppColors.success),
                                foregroundColor: AppGlass.labelOn(colorScheme, AppColors.success),
                                padding: EdgeInsets.symmetric(vertical: 10),
                                expand: true,
                                onPressed: { onApprove?(item.id) }
                            ) {
                                Text(L10n.approvalApprove)
                                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(.all(14))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { life.mounted = true }
        .onDisappear { if AppRouter.shared.path.isEmpty { life.mounted = false } }
    }

    private var requesterAvatar: some View {
        // Inisial selalu ada; foto menutupinya bila berhasil dimuat (dulu lingkaran kosong bila fotonya gagal dimuat).
        let initial = Text(!item.requestedByName.isEmpty ? String(item.requestedByName.first!).uppercased() : "?")
            .style(TextStyle.titleMedium.copyWith(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
        return ZStack {
            Circle().fill(AppColors.primary.withValues(alpha: 0.15))
            if let avatar = item.requestedByAvatar {
                CachedNetworkImage(imageUrl: avatar, placeholder: { initial }, errorWidget: { initial })
                    .frame(width: 24, height: 24)
                    .clipShape(Circle())
            } else {
                initial
            }
        }
        .frame(width: 24, height: 24)
    }
}

struct ApprovalModuleBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let module: String
    let label: String

    private var color: Color { ApprovalModuleBadge.colorOf(module) }

    private var icon: IconData { ApprovalModuleBadge.iconOf(module) }

    static func colorOf(_ module: String) -> Color {
        switch module {
        case "expense": return Color(hex: 0xFFF57C00)
        case "settlement": return Color(hex: 0xFF0288D1)
        case "reimbursement": return Color(hex: 0xFFC2185B)
        case "pettycash": return Color(hex: 0xFF2E7D32)
        case "task": return Color(hex: 0xFF26C6DA)
        case "project": return Color(hex: 0xFF1D82F5)
        case "finance": return Color(hex: 0xFF66BB6A)
        case "ticket": return Color(hex: 0xFFFF7043)
        default: return AppColors.primary
        }
    }

    static func iconOf(_ module: String) -> IconData {
        switch module {
        case "expense": return Icons.payments_rounded
        case "settlement": return Icons.fact_check_rounded
        case "reimbursement": return Icons.receipt_long_rounded
        case "pettycash": return Icons.savings_rounded
        case "task": return Icons.task_alt_rounded
        case "project": return Icons.folder_rounded
        case "finance": return Icons.account_balance_wallet_rounded
        case "ticket": return Icons.confirmation_number_rounded
        default: return Icons.description_rounded
        }
    }

    private var resolvedLabel: String {
        switch module {
        case "expense": return L10n.financeAdvance
        case "settlement": return L10n.financeSettlement
        case "reimbursement": return L10n.financeReimbursement
        case "pettycash": return L10n.financePettyCash
        case "task": return L10n.dashboardTask
        case "project": return L10n.project
        case "finance": return L10n.finance
        case "ticket": return L10n.ticket
        default: return !label.isEmpty ? label : L10n.approvalModuleGeneral
        }
    }

    var body: some View {
        let ink = AppGlass.of(colorScheme).chipInk(color)
        HStack(spacing: 0) {
            Icon(icon, size: 12, color: ink)
            Spacer().frame(width: 4)
            Text(resolvedLabel)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: ink))
        }
        .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 4))
        .background(RoundedRectangle(cornerRadius: 8).fill(color.withValues(alpha: 0.12)))
    }
}

private struct ApprovalStatusBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let status: ApprovalStatus

    var body: some View {
        let isApproved = status == .approved
        let color = isApproved ? AppColors.success : AppColors.error
        let label = isApproved ? L10n.approvalApprovedLabel : L10n.approvalRejectedLabel
        let icon = isApproved ? Icons.check_circle_rounded : Icons.cancel_rounded
        let ink = AppGlass.of(colorScheme).chipInk(color)

        HStack(spacing: 0) {
            Icon(icon, size: 11, color: ink)
            Spacer().frame(width: 2)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w600, color: ink))
        }
        .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 2))
        .background(RoundedRectangle(cornerRadius: 8).fill(color.withValues(alpha: 0.12)))
    }
}

private struct ApprovalErrorState: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 52, color: AppColors.textDisabled)
            Spacer().frame(height: 12)
            Text(message)
                .style(TextStyle(color: AppGlass.of(colorScheme).ink2))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 16)
            ApprovalFilledButton(
                backgroundColor: AppColors.primary,
                foregroundColor: AppGlass.labelOn(colorScheme, AppColors.primary),
                padding: EdgeInsets.fromLTRB(16, 0, 24, 0),
                onPressed: onRetry
            ) {
                HStack(spacing: 8) {
                    Icon(Icons.refresh_rounded, size: 18)
                    Text(L10n.retry).style(nil)
                }
            }
        }
        .padding(.all(32))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ApprovalFilledButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let backgroundColor: Color
    var foregroundColor: Color? = nil
    var radius: CGFloat = 10
    var padding: EdgeInsets = EdgeInsets.symmetric(horizontal: 24)
    var expand = false
    let onPressed: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        let fg = foregroundColor ?? MaterialScheme.of(colorScheme).onPrimary
        Button {
            onPressed()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
                .iconTheme(color: fg, size: 18)
                .padding(padding)
                .frame(maxWidth: expand ? .infinity : nil)
                .frame(minWidth: 64, minHeight: 40)
                .background(RoundedRectangle(cornerRadius: radius).fill(backgroundColor))
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: radius))
        .frame(minHeight: 48)
    }
}

private struct ApprovalOutlinedButton<Label: View>: View {
    let foregroundColor: Color
    let borderColor: Color
    var radius: CGFloat = 10
    let onPressed: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            onPressed()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: foregroundColor))
                .padding(EdgeInsets.symmetric(vertical: 10))
                .frame(maxWidth: .infinity)
                .frame(minWidth: 64, minHeight: 40)
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(borderColor, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor, radius: radius))
        .frame(minHeight: 48)
    }
}

private struct ApprovalTabPager<Content: View>: View {
    let count: Int
    @Binding var page: Int?
    @Binding var progress: CGFloat
    @ViewBuilder let content: (Int) -> Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { index in
                        content(index)
                            .containerRelativeFrame([.horizontal, .vertical])
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.width > 0 ? geometry.contentOffset.x / geometry.containerSize.width : 0
            } action: { _, newValue in
                progress = newValue
            }
            .onAppear {
                if let page, page > 0 {
                    proxy.scrollTo(page, anchor: .leading)
                }
            }
        }
    }
}

private final class ScreenLife {
    var mounted = true
}
