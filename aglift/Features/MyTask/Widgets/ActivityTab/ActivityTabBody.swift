import SwiftUI

struct ActivityTabBody: View {
    let provider: MyTaskViewModel
    let isDark: Bool
    let taskId: Int
    let onRefresh: () async -> Void

    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.safeBottom) private var safeBottom

    @State private var filter = 0

    init(
        provider: MyTaskViewModel,
        isDark: Bool,
        taskId: Int,
        onRefresh: @escaping () async -> Void
    ) {
        self.provider = provider
        self.isDark = isDark
        self.taskId = taskId
        self.onRefresh = onRefresh
    }

    private func confirmDelete(_ item: ActivityItem) async {
        let mounted = AppRouter.shared.mountedCheck()
        let confirmed = await CustomAlertDialog.show(
            title: L10n.delete,
            message: item.isComment
                ? L10n.taskCommentDeleteConfirm
                : L10n.taskNoteDeleteConfirm,
            confirmLabel: L10n.delete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        if confirmed != true || !mounted() { return }

        let ok: Bool
        if item.isComment {
            ok = await provider.deleteComment(taskId, item.id)
        } else {
            ok = await provider.deleteNote(taskId, item.id)
        }

        if !ok && mounted() {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating,
                margin: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16),
                radius: 12
            ) {
                Text(provider.actionError ??
                    (item.isComment
                        ? L10n.taskCommentDeleteFailed
                        : L10n.taskNoteDeleteFailed)).style(nil)
            })
        }
    }

    private func openViewSheet(_ item: ActivityItem) {
        let access = AccessRules(perm: perm, entity: entityProvider)
        let canEdit = !provider.isTaskLocked(taskId) &&
            (item.isComment
                ? access.canEditComment(item.userId)
                : access.canEditNote(item.userId))
        let canReact = access.canViewComments
        let isDark = self.isDark
        let taskId = self.taskId
        let provider = self.provider
        let openEdit = openEditSheet
        Task {
            await Presenter.showModalBottomSheet(isScrollControlled: true, backgroundColor: .clear, topRadius: 20) {
                ViewActivitySheet(
                    item: item,
                    isDark: isDark,
                    taskId: taskId,
                    provider: provider,
                    onEdit: { openEdit(item) },
                    canEdit: canEdit,
                    canReact: canReact
                )
            }
        }
    }

    private func openEditSheet(_ item: ActivityItem) {
        let isDark = self.isDark
        let taskId = self.taskId
        let provider = self.provider
        Task {
            await Presenter.showModalBottomSheet(isScrollControlled: true, backgroundColor: .clear, topRadius: 20) {
                EditActivitySheet(
                    item: item,
                    taskId: taskId,
                    provider: provider,
                    isDark: isDark
                )
            }
        }
    }

    private func groupLabel(_ dt: DateTime?, _ isId: Bool) -> String {
        guard let dt else { return "" }
        let now = DateTime.now()
        let today = DateTime(now.year, now.month, now.day)
        let itemDay = DateTime(dt.year, dt.month, dt.day)
        let diff = today.difference(itemDay).inDays

        if diff <= 0 { return L10n.sectionToday }
        let locale = isId ? "id_ID" : "en_US"
        if diff == 1 { return L10n.yesterday }
        if diff < 7 { return DateFormat("EEEE", locale).format(dt) }
        return DateFormat("d MMM yyyy", locale).format(dt)
    }

    var body: some View {
        let isDark = self.isDark
        let isId = L10n.languageCode == "id"

        let access = AccessRules(perm: perm, entity: entityProvider)
        let locked = provider.isTaskLocked(taskId)
        let canViewComment = access.canViewComments
        let canViewNote = access.canViewNotes

        var allItems: [ActivityItem] = []
        if canViewComment {
            for c in provider.comments { allItems.append(ActivityItem.fromComment(c)) }
        }
        if canViewNote {
            for n in provider.notes { allItems.append(ActivityItem.fromNote(n)) }
        }
        allItems.sort { a, b in
            if a.createdAt == nil && b.createdAt == nil { return false }
            if a.createdAt == nil { return false }
            if b.createdAt == nil { return true }
            return b.createdAt!.compareTo(a.createdAt!) < 0
        }

        let effectiveFilter =
            (filter == 1 && !canViewComment) || (filter == 2 && !canViewNote)
                ? 0
                : filter

        let filtered = effectiveFilter == 1
            ? allItems.filter { $0.isComment }
            : effectiveFilter == 2
                ? allItems.filter { !$0.isComment }
                : allItems

        let commentCount = allItems.filter { $0.isComment }.count
        let noteCount = allItems.filter { !$0.isComment }.count

        let isLoading = provider.isLoadingComments || provider.isLoadingNotes

        return VStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 0) {
                    Icon(Icons.history_rounded, size: 15, color: AppGlass.of(isDark ? .dark : .light).ink2)
                    Spacer().frame(width: 6)
                    Text(L10n.taskActivity)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w700,
                            color: isDark
                                ? Color.white.withValues(alpha: 0.7)
                                : AppGlass.of(isDark ? .dark : .light).ink2,
                            letterSpacing: 0.3
                        ))
                    Spacer(minLength: 0)
                }
                if canViewComment || canViewNote {
                    HStack(alignment: .center, spacing: 0) {
                        if canViewComment && canViewNote {
                            ActivityPill(
                                label: L10n.all,
                                selected: effectiveFilter == 0,
                                onTap: { filter = 0 },
                                count: allItems.isEmpty ? nil : allItems.count
                            )
                            Spacer().frame(width: 6)
                        }
                        if canViewComment {
                            ActivityPill(
                                label: L10n.taskComments,
                                selected: effectiveFilter == 1 ||
                                    (effectiveFilter == 0 && !canViewNote),
                                onTap: { filter = 1 },
                                count: commentCount > 0 ? commentCount : nil
                            )
                            if canViewNote { Spacer().frame(width: 6) }
                        }
                        if canViewNote {
                            ActivityPill(
                                label: L10n.taskNotes,
                                selected: effectiveFilter == 2 ||
                                    (effectiveFilter == 0 && !canViewComment),
                                onTap: { filter = 2 },
                                count: noteCount > 0 ? noteCount : nil
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.fromLTRB(16, 12, 16, canViewComment || canViewNote ? 4 : 12))
            .frame(maxWidth: .infinity, alignment: .leading)

            CenteredRefreshIndicator(onRefresh: { await onRefresh() }) {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 0) {
                        if locked && (canViewComment || canViewNote) {
                            LockedHint(label: L10n.taskLockedHint)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.bottom, 10)
                        }
                        if !canViewComment && !canViewNote {
                            ActivityAccessDenied(isDark: isDark)
                        } else if isLoading && allItems.isEmpty {
                            ActivityShimmer(isDark: isDark)
                        } else if filtered.isEmpty {
                            ActivityEmpty(
                                isDark: isDark,
                                hasItems: !allItems.isEmpty,
                                message: effectiveFilter == 1 ||
                                    (effectiveFilter == 0 && !canViewNote)
                                    ? L10n.activityNoComments
                                    : effectiveFilter == 2 ||
                                        (effectiveFilter == 0 && !canViewComment)
                                        ? L10n.activityNoNotes
                                        : L10n.taskNoActivity
                            )
                        } else {
                            ForEach(buildGroupedRows(filtered, isId)) { row in
                                switch row {
                                case let .separator(label):
                                    ActivityDateSeparator(label: label, isDark: isDark)
                                case let .tile(item):
                                    tile(
                                        item,
                                        isDark: isDark,
                                        access: access,
                                        locked: locked
                                    )
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Ruang akhir = tumpukan dua tombol mengambang (16 + 56 + 8 + 48)
                    // + jarak 8 + area aman, supaya kartu terakhir bisa digulir
                    // sampai di atas kedua tombol.
                    .padding(.fromLTRB(16, 4, 16, 136 + safeBottom))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func buildGroupedRows(_ items: [ActivityItem], _ isId: Bool) -> [ActivityRow] {
        var rows: [ActivityRow] = []
        var lastLabel: String?

        for item in items {
            let label = groupLabel(item.createdAt, isId)
            if label != lastLabel {
                lastLabel = label
                if !label.isEmpty {
                    rows.append(.separator(label))
                }
            }
            rows.append(.tile(item))
        }

        return rows
    }

    private func tile(
        _ item: ActivityItem,
        isDark: Bool,
        access: AccessRules,
        locked: Bool
    ) -> some View {
        let indicatorColor = item.isComment ? AppColors.primary : AppColors.teal
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let noteBg: Color? = item.isComment
            ? nil
            : Color.alphaBlend(
                AppColors.teal.withValues(alpha: isDark ? 0.08 : 0.06),
                cardColor
            )

        return SwipeActivityTile(
            onTap: { openViewSheet(item) },
            onEdit: !locked
                && (item.isComment
                    ? access.canEditComment(item.userId)
                    : access.canEditNote(item.userId))
                ? { openEditSheet(item) }
                : nil,
            onDelete: !locked
                && (item.isComment
                    ? access.canDeleteComment(item.userId)
                    : access.canDeleteNote(item.userId))
                ? { Task { await confirmDelete(item) } }
                : nil,
            cardColor: noteBg ?? cardColor,
            borderColor: indicatorColor.withValues(alpha: isDark ? 0.15 : 0.12),
            indicatorColor: indicatorColor
        ) {
            ActivityTile(item: item, isDark: isDark)
        }
        .padding(.only(bottom: 10))
    }
}

private enum ActivityRow: Identifiable {
    case separator(String)
    case tile(ActivityItem)

    var id: String {
        switch self {
        case let .separator(label):
            return "separator_\(label)"
        case let .tile(item):
            return "activity_\(item.isComment ? "c" : "n")_\(item.id)"
        }
    }
}

private struct ActivityAccessDenied: View {
    let isDark: Bool

    var body: some View {
        GlassSurface(padding: .symmetric(horizontal: 20, vertical: 32), width: .infinity, borderRadius: .circular(14), alignment: .center) {
            VStack(alignment: .center, spacing: 0) {
                Icon(
                    Icons.lock_outline_rounded,
                    size: 24,
                    color: AppColors.error.withValues(alpha: 0.6)
                )
                .frame(width: 52, height: 52)
                .background(
                    Circle().fill(AppColors.error.withValues(alpha: isDark ? 0.12 : 0.08))
                )
                Spacer().frame(height: 12)
                Text(L10n.accessDenied)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark
                            ? Color.white.withValues(alpha: 0.45)
                            : AppGlass.of(isDark ? .dark : .light).ink2,
                        height: 1.5
                    ))
                    .multilineTextAlignment(.center)
            }
        }
    }
}

private struct ActivityDateSeparator: View {
    let label: String
    let isDark: Bool

    var body: some View {
        let lineColor = isDark
            ? Color.white.withValues(alpha: 0.10)
            : Color.black.withValues(alpha: 0.08)
        HStack(alignment: .center, spacing: 0) {
            FDivider(height: 1, thickness: 1, color: lineColor)
                .frame(maxWidth: .infinity)
            Text(label)
                .style(TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: .w600,
                    color: isDark
                        ? Color.white.withValues(alpha: 0.35)
                        : AppGlass.of(isDark ? .dark : .light).ink2,
                    letterSpacing: 0.3
                ))
                .fixedSize()
                .padding(.symmetric(horizontal: 10))
            FDivider(height: 1, thickness: 1, color: lineColor)
                .frame(maxWidth: .infinity)
        }
        .padding(.only(top: 4, bottom: 10))
    }
}

private struct ActivityEmpty: View {
    let isDark: Bool
    let hasItems: Bool
    let message: String

    var body: some View {
        GlassSurface(padding: .symmetric(horizontal: 20, vertical: 32), width: .infinity, borderRadius: .circular(14), alignment: .center) {
            VStack(alignment: .center, spacing: 0) {
                Icon(
                    hasItems
                        ? Icons.filter_list_off_rounded
                        : Icons.chat_bubble_outline_rounded,
                    size: 24,
                    color: AppColors.primary.withValues(alpha: 0.6)
                )
                .frame(width: 52, height: 52)
                .background(
                    Circle().fill(AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.08))
                )
                Spacer().frame(height: 12)
                Text(message)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark
                            ? Color.white.withValues(alpha: 0.45)
                            : AppGlass.of(isDark ? .dark : .light).ink2,
                        height: 1.5
                    ))
                    .multilineTextAlignment(.center)
            }
        }
    }
}

private struct ActivityShimmer: View {
    let isDark: Bool

    var body: some View {
        let baseColor = isDark
            ? Color.white.withValues(alpha: 0.06)
            : Color.black.withValues(alpha: 0.06)
        let highlightColor = isDark
            ? Color.white.withValues(alpha: 0.12)
            : Color.black.withValues(alpha: 0.12)

        cards
            .opacity(0)
            .overlay {
                TimelineView(.animation) { context in
                    let ms = context.date.timeIntervalSinceReferenceDate * 1000
                    let percent = ms.truncatingRemainder(dividingBy: 1500) / 1500
                    LinearGradient(
                        stops: [
                            .init(color: baseColor, location: 0.0),
                            .init(color: baseColor, location: 0.35),
                            .init(color: highlightColor, location: 0.5),
                            .init(color: baseColor, location: 0.65),
                            .init(color: baseColor, location: 1.0),
                        ],
                        startPoint: UnitPoint(x: -2 + 2 * percent, y: 0),
                        endPoint: UnitPoint(x: 1 + 2 * percent, y: 0.5)
                    )
                }
                .mask { cards }
            }
    }

    private var cards: some View {
        VStack(alignment: .center, spacing: 0) {
            ForEach(0..<3, id: \.self) { i in
                card(isLong: i == 1)
                    .padding(.only(bottom: 10))
            }
        }
    }

    private func card(isLong: Bool) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 0) {
                    Circle()
                        .fill(Colors.white)
                        .frame(width: 32, height: 32)
                    Spacer().frame(width: 10)
                    VStack(alignment: .leading, spacing: 0) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Colors.white)
                            .frame(width: 90, height: 10)
                        Spacer().frame(height: 4)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Colors.white)
                            .frame(width: 60, height: 8)
                    }
                }
                Spacer().frame(height: 10)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Colors.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 10)
                Spacer().frame(height: 4)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Colors.white)
                    .frame(maxWidth: isLong ? .infinity : 180)
                    .frame(height: 10)
            }
            .padding(.fromLTRB(10, 12, 14, 12))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 3) // luar-skala: ruang strip kiri 3 px (Flutter: Border(left: 3))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12)
                .fill(Colors.white)
                .frame(width: 3)
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppGlass.of(isDark ? .dark : .light).fill)
        )
    }
}
