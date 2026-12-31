import SwiftUI

struct TaskCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm

    let task: TaskModel
    let isDark: Bool
    let onTap: () -> Void

    @State private var isExpanded = false
    @State private var isFetchPending = false
    @State private var menuAnchor: CGRect = .zero

    private static func parseHexColor(_ hex: String) -> Color {
        var clean = hex
        if let r = clean.range(of: "#") { clean.replaceSubrange(r, with: "") }
        let source = (clean.utf16.count == 6 ? "FF\(clean)" : clean).trimmingCharacters(in: .whitespacesAndNewlines)
        if let v = Int64(source, radix: 16) {
            return Color(hex: UInt32(truncatingIfNeeded: v))
        }
        if let v = UInt64(source, radix: 16) {
            return Color(hex: UInt32(truncatingIfNeeded: v))
        }
        return AppColors.primary
    }

    private func dueDateLabel() -> String {
        if task.isCompleted {
            if let completedAt = task.completedAt {
                return L10n.taskDoneOn(DateFormat("d MMM", AppDateFormatter.localeTag).format(completedAt))
            }
            let d = task.dueDateTime
            return d != nil ? DateFormat("d MMM", AppDateFormatter.localeTag).format(d!) : ""
        }
        guard let d = task.dueDateTime else { return "" }
        if task.isDueToday { return L10n.dueToday }
        let now = DateTime.now()
        let todayDate = DateTime(now.year, now.month, now.day)
        let dueDate = DateTime(d.year, d.month, d.day)
        if task.isOverdue {
            let days = todayDate.difference(dueDate).inDays
            return L10n.daysLate(days < 1 ? 1 : days)
        }
        let diff = dueDate.difference(todayDate).inDays
        if diff == 1 { return L10n.dueTomorrow }
        if diff <= 7 { return L10n.daysLeft(diff) }
        return DateFormat("d MMM", AppDateFormatter.localeTag).format(d)
    }

    private func toggleExpand() {
        if !isExpanded && !provider.hasLoadedSubTasksFor(task.id) {
            let taskId = task.id
            isFetchPending = true
            Task {
                await provider.fetchSubTasks(taskId)
                isFetchPending = false
            }
        }
        isExpanded.toggle()
    }

    private func confirmDelete() async {
        let confirmed = await Presenter.showDialog {
            TaskDeleteDialog()
        } as? Bool
        if confirmed == true {
            let success = await provider.deleteTask(task.id)
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: success ? AppColors.successStrong : AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(success
                    ? L10n.taskDeleteSuccess
                    : provider.actionError ?? L10n.taskDeleteFailed).style(nil)
            })
        }
    }

    private func duplicateTask() async {
        let success = await provider.duplicateTask(task.id)
        ScaffoldMessenger.shared.showSnackBar(SnackBar(
            backgroundColor: success ? AppColors.successStrong : AppColors.errorStrong,
            behavior: .floating
        ) {
            Text(success
                ? L10n.taskDuplicateSuccess
                : provider.actionError ?? L10n.taskDuplicateFailed).style(nil)
        })
    }

    private func openMenu(canDup: Bool, canDel: Bool) {
        var items: [PopupMenuItemData<String>] = []
        if canDup {
            items.append(PopupMenuItemData(value: "duplicate") {
                HStack(spacing: 0) {
                    Icon(Icons.copy_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                    Spacer().frame(width: 10)
                    Text(L10n.taskMenuDuplicate).style(nil)
                }
            })
        }
        if canDel {
            items.append(PopupMenuItemData(value: "delete") {
                HStack(spacing: 0) {
                    Icon(Icons.delete_outline_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.error))
                    Spacer().frame(width: 10)
                    Text(L10n.taskMenuDelete).style(TextStyle(color: AppGlass.of(colorScheme).textInk(AppColors.error)))
                }
            })
        }
        let anchor = menuAnchor
        Task {
            let value = await TaskCardPopupMenu.show(anchor: anchor, items: items, radius: 12)
            if value == "delete" {
                await confirmDelete()
            } else if value == "duplicate" {
                await duplicateTask()
            }
        }
    }

    var body: some View {
        let priorityColor = PriorityUtils.colorOf(task.priority)
        let shape = RoundedRectangle(cornerRadius: 16)
        let canDup = perm.can(AppPermissions.addTasks)
        let canDel = task.canDelete ?? perm.can(AppPermissions.deleteTasks)
        let hasMenu = canDup || canDel

        GlassSurface(
            outline: task.isOverdue && !task.isCompleted
                ? AppColors.error.withValues(alpha: 0.45)
                : nil
        ) {
            VStack(alignment: .leading, spacing: 0) {
                mainContent(priorityColor: priorityColor, hasMenu: hasMenu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 4)
                    .background(alignment: .leading) {
                        Rectangle().fill(priorityColor).frame(width: 4)
                    }

                TaskCardAnimatedSize(animation: .easeInOutCubic(0.32)) {
                    if isExpanded {
                        SubTaskAccordion(
                            taskId: task.id,
                            isDark: isDark,
                            locked: task.isContentLocked,
                            isFetchPending: isFetchPending,
                            onViewMore: onTap
                        )
                    } else {
                        Color.clear.frame(maxWidth: .infinity).frame(height: 0)
                    }
                }
            }
            .overlay(alignment: .topLeading) {
                if task.subTaskCount > 0 {
                    Color.clear
                        .frame(width: 38, height: 40)
                        .contentShape(Rectangle())
                        .pressable { toggleExpand() }
                        .padding(.leading, 4)
                        .padding(.top, 2)
                }
            }
            .overlay(alignment: .topTrailing) {
                if hasMenu {
                    MaterialTooltip(message: MaterialLocalizations.showMenuTooltip) {
                        TaskCardMenuHitArea { openMenu(canDup: canDup, canDel: canDel) }
                    }
                    .readGlobalFrame($menuAnchor)
                    .padding(.top, 1)
                }
            }
        }
        .contentShape(shape)
        .pressable(scale: true) { onTap() }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.environment["AGLIFT_CARD_EXPAND"] == "\(task.id)" {
                DebugLaunch.after(3.0) { if !isExpanded { toggleExpand() } }
            }
        }
        #endif
    }

    @ViewBuilder
    private func mainContent(priorityColor: Color, hasMenu: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                if task.subTaskCount > 0 {
                    Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: isExpanded ? AppGlass.of(colorScheme).accentInk(AppColors.primary) : AppGlass.of(colorScheme).ink2
                    )
                    .animation(.easeOutCubic(0.25)) { content in
                        content.rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .padding(.trailing, 6)
                    .fixedSize()
                }
                Text(task.heading)
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark
                            ? Color.white.withValues(alpha: task.isCompleted ? 0.5 : 1.0)
                            : AppColors.textPrimary.withValues(alpha: task.isCompleted ? 0.5 : 1.0),
                        height: 1.35,
                        decoration: task.isCompleted ? .lineThrough : nil,
                        decorationColor: AppColors.textDisabled
                    ))
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let columnName = task.boardColumnName {
                    Spacer().frame(width: 8)
                    StatusBadge(
                        label: PriorityUtils.columnLabel(columnName),
                        color: PriorityUtils.statusColorOf(task.boardColumnSlug),
                        isCompleted: task.isCompleted
                    )
                }
                if hasMenu {
                    Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: isDark ? Color.white.withValues(alpha: 0.4) : AppGlass.of(colorScheme).ink2
                    )
                    .padding(.leading, 6)
                    .fixedSize()
                }
            }

            Spacer().frame(height: 8)
            if let projectName = task.projectName, !projectName.isEmpty {
                HStack(spacing: 0) {
                    Icon(Icons.folder_outlined, size: 11, color: AppGlass.of(colorScheme).ink2)
                    Spacer().frame(width: 2)
                    Text(projectName)
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(colorScheme).ink2))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    DueDatePill(task: task, label: dueDateLabel())
                        .fixedSize(horizontal: true, vertical: false)
                }
                Spacer().frame(height: 8)
                HStack(spacing: 0) {
                    MiniBadge(label: PriorityUtils.labelOf(task.priority), color: priorityColor)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    if !task.members.isEmpty {
                        MemberAvatars(members: task.members)
                    }
                }
            } else {
                HStack(spacing: 0) {
                    MiniBadge(label: PriorityUtils.labelOf(task.priority), color: priorityColor)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    if !task.members.isEmpty {
                        MemberAvatars(members: task.members)
                        Spacer().frame(width: 8)
                    }
                    DueDatePill(task: task, label: dueDateLabel())
                        .fixedSize(horizontal: true, vertical: false)
                }
            }

            if task.categoryName != nil || !task.labels.isEmpty {
                Spacer().frame(height: 6)
                Wrap(spacing: 4, runSpacing: 4) {
                    if let categoryName = task.categoryName {
                        MiniBadge(label: categoryName, color: AppColors.teal)
                    }
                    ForEach(Array(task.labels.enumerated()), id: \.offset) { _, l in
                        MiniBadge(label: l.labelName, color: TaskCard.parseHexColor(l.color))
                    }
                }
            }
        }
        .padding(.fromLTRB(12, 12, 8, 12))
    }
}

private struct TaskCardMenuHitArea: View {
    @Environment(\.tooltipGate) private var tooltipGate
    let onTap: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 36, height: 40)
            .contentShape(Rectangle())
            .pressable {
                if tooltipGate?.consumeTap() == true { return }
                onTap()
            }
    }
}

struct TaskDeleteDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AlertDialogView(radius: 16) {
            Text(L10n.taskDeleteDialogTitle)
                .style(TextStyle(fontWeight: .w700))
        } content: {
            Text(L10n.taskDeleteDialogContent).style(nil)
        } actions: {
            TextButtonView(onPressed: { modal?.pop(false) }) {
                Text(L10n.cancel).style(nil)
            }
            .frame(minHeight: 48)
            TextButtonView(foregroundColor: AppGlass.of(colorScheme).textInk(AppColors.error), onPressed: { modal?.pop(true) }) {
                Text(L10n.taskDeleteConfirm).style(nil)
            }
            .frame(minHeight: 48)
        }
    }
}

private struct SubTaskAccordion: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(MyTaskViewModel.self) private var provider

    let taskId: Int
    let isDark: Bool
    let locked: Bool
    let isFetchPending: Bool
    let onViewMore: () -> Void

    private static let maxVisible = 5

    var body: some View {
        let allSubTasks = provider.subTasksFor(taskId).filter { $0.nodes == 0 }
        let tree = SubTaskTree.of(provider.subTasksFor(taskId))
        let isLoading = provider.isLoadingSubTasksFor(taskId) || isFetchPending
        let visible = Array(allSubTasks.prefix(SubTaskAccordion.maxVisible))
        let hasMore = allSubTasks.count > SubTaskAccordion.maxVisible

        let divColor = AppGlass.of(colorScheme).sep

        VStack(alignment: .leading, spacing: 0) {
            FDivider(height: 1, color: divColor)

            if isLoading {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 18)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            } else if allSubTasks.isEmpty {
                Text(L10n.subTaskEmpty)
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        color: AppGlass.of(colorScheme).ink2
                    ))
                    .padding(.fromLTRB(16, 12, 16, 14))
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(visible.enumerated()), id: \.offset) { i, subTask in
                        if i > 0 {
                            FDivider(height: 1, color: divColor)
                        }
                        SubTaskRow(subTask: subTask, taskId: taskId, isDark: isDark, locked: locked, lockedByChildren: tree.hasIncompleteDescendant(subTask.id))
                    }
                }
                .padding(.fromLTRB(0, 8, 0, hasMore ? 0 : 8))

                if hasMore {
                    FDivider(height: 1, color: divColor)
                    HStack(spacing: 0) {
                        Icon(
                            Icons.checklist_rounded,
                            size: 14,
                            color: AppGlass.of(colorScheme).accentInk(AppColors.primary).withValues(alpha: 0.8)
                        )
                        Spacer().frame(width: 6)
                        Text(L10n.subTaskViewAll(allSubTasks.count))
                            .style(TextStyle(
                                fontSize: AppFontSize.small,
                                fontWeight: .w600,
                                color: AppGlass.of(colorScheme).accentInk(AppColors.primary)
                            ))
                        Spacer(minLength: 0)
                        Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 11,
                            color: AppGlass.of(colorScheme).accentInk(AppColors.primary)
                        )
                    }
                    .padding(.symmetric(horizontal: 16, vertical: 10))
                    .contentShape(Rectangle())
                    .pressable { onViewMore() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SubTaskRow: View {
    @Environment(MyTaskViewModel.self) private var provider

    let subTask: SubTaskModel
    let taskId: Int
    let isDark: Bool
    let locked: Bool
    let lockedByChildren: Bool

    private func showChildrenHint() {
        Fluttertoast.showToast(
            msg: L10n.subTaskFinishChildrenFirst,
            timeInSecForIosWeb: 2
        )
    }

    private func toggle() async {
        let fallback = L10n.generalError
        let ok = await provider.toggleSubTask(
            taskId,
            subTask.id,
            subTask.isComplete
        )
        if !ok {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(provider.actionError ?? fallback).style(nil)
            })
        }
    }

    var body: some View {
        let isComplete = subTask.isComplete
        let textColor = isDark
            ? Color.white.withValues(alpha: isComplete ? 0.5 : 0.85)
            : AppColors.textPrimary.withValues(alpha: isComplete ? 0.62 : 1.0)

        let dueLabel: String = {
            if let due = subTask.dueDate, let d = DateTime.tryParse(due) {
                return DateFormat("d MMM", AppDateFormatter.localeTag).format(d)
            }
            return ""
        }()

        let boxColor = isComplete ? AppColors.success : Color.clear
        let boxBorder = isComplete
            ? AppColors.success
            : isDark
                ? Color.white.withValues(alpha: 0.3)
                : AppColors.textDisabled

        HStack(spacing: 0) {
            ZStack {
                if isComplete {
                    Icon(Icons.check_rounded, size: 13, color: .white)
                }
            }
            .frame(width: 20, height: 20)
            .animation(.linear(duration: 0.2)) { content in
                content.background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 6).fill(boxColor)
                        RoundedRectangle(cornerRadius: 6).strokeBorder(boxBorder, lineWidth: 1.8)
                    }
                )
            }
            .frame(width: 40, height: 40)
            // Terkunci sub-item: ketukan hanya memunculkan petunjuk, jadi getarnya peringatan.
            .subTaskOnTap(locked ? nil : lockedByChildren ? { showChildrenHint() } : { Task { await toggle() } }, haptic: lockedByChildren ? .warning : .light)

            Text(subTask.title)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    color: textColor,
                    decoration: isComplete ? .lineThrough : nil,
                    decorationColor: AppColors.textDisabled
                ))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !dueLabel.isEmpty {
                Spacer().frame(width: 8)
                Text(dueLabel)
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w500,
                        color: subTask.isOverdue
                            ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.error)
                            : AppGlass.of(isDark ? .dark : .light).ink2
                    ))
                    .padding(.symmetric(horizontal: 6, vertical: 2))
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(subTask.isOverdue
                                ? AppColors.error.withValues(alpha: 0.1)
                                : isDark
                                    ? Color.white.withValues(alpha: 0.06)
                                    : AppColors.grey100)
                    )
                    .fixedSize()
            }
        }
        .padding(.fromLTRB(6, 2, 16, 2))
    }
}

private struct CodeBadge: View {
    let code: String
    let isDark: Bool

    var body: some View {
        Text(code)
            .style(TextStyle(
                fontSize: AppFontSize.micro,
                fontWeight: .w700,
                color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary),
                letterSpacing: 0.3
            ))
            .padding(.symmetric(horizontal: 6, vertical: 2))
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.08))
            )
    }
}

private struct DueDatePill: View {
    @Environment(\.colorScheme) private var colorScheme
    let task: TaskModel
    let label: String

    var body: some View {
        if label.isEmpty {
            EmptyView()
        } else {
            let isOverdue = task.isOverdue && !task.isCompleted
            let isToday = task.isDueToday && !task.isCompleted
            let isCompleted = task.isCompleted

            let textColor: Color = AppGlass.of(colorScheme).chipInk(isCompleted
                ? AppColors.success
                : isOverdue
                    ? AppColors.error
                    : isToday
                        ? Color(hex: 0xFFF57C00)
                        : AppGlass.of(colorScheme).ink2)

            let bgColor: Color? = isOverdue ? AppColors.error.withValues(alpha: 0.1) : nil

            HStack(spacing: 0) {
                Icon(
                    isCompleted
                        ? Icons.check_circle_rounded
                        : isOverdue
                            ? Icons.warning_amber_rounded
                            : Icons.event_rounded,
                    size: 11,
                    color: textColor
                )
                Spacer().frame(width: 2)
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.caption,
                        fontWeight: .w500,
                        color: textColor
                    ))
            }
            .padding(bgColor != nil ? .symmetric(horizontal: 6, vertical: 2) : .zero)
            .background {
                if let bgColor {
                    RoundedRectangle(cornerRadius: 6).fill(bgColor)
                }
            }
        }
    }
}

private struct MiniBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color

    var body: some View {
        Text(label)
            .style(TextStyle(
                fontSize: AppFontSize.micro,
                fontWeight: .w600,
                color: AppGlass.of(colorScheme).chipInk(color)
            ))
            .lineLimit(1)
            .padding(.symmetric(horizontal: 6 + 1, vertical: 2 + 1))
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 6).fill(color.withValues(alpha: 0.1))
                    RoundedRectangle(cornerRadius: 6).strokeBorder(color.withValues(alpha: 0.22), lineWidth: 1)
                }
            )
    }
}

private struct StatusBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color
    var isCompleted: Bool = false

    var body: some View {
        TaskCardMaxWidth(maxWidth: 108) {
            HStack(spacing: 0) {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .background {
                        if !isCompleted {
                            ShadowLayers(shape: Circle(), shadows: [
                                BoxShadow(
                                    color: color.withValues(alpha: 0.45),
                                    blurRadius: 4,
                                    spreadRadius: 1
                                ),
                            ])
                        }
                    }
                Spacer().frame(width: 4)
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w700,
                        color: AppGlass.of(colorScheme).chipInk(color),
                        letterSpacing: 0.15
                    ))
                    .lineLimit(1)
            }
            .padding(.symmetric(horizontal: 8 + 1, vertical: 4 + 1))
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 7).fill(color.withValues(alpha: 0.12))
                    RoundedRectangle(cornerRadius: 7).strokeBorder(color.withValues(alpha: 0.28), lineWidth: 1)
                }
            )
        }
    }
}

private struct MemberAvatars: View {
    @Environment(\.colorScheme) private var colorScheme
    let members: [TaskMemberModel]

    var body: some View {
        let show = Array(members.prefix(3))
        let extra = members.count - 3
        let spacerWidth = (CGFloat(show.count) * 14.0) + 22 + (extra > 0 ? 14.0 : 0)

        ZStack(alignment: .topLeading) {
            ForEach(Array(show.enumerated()), id: \.offset) { i, m in
                Text(!m.name.isEmpty ? String(m.name.prefix(1)).uppercased() : "?")
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w700,
                        color: .white
                    ))
                    .fixedSize()
                    .frame(width: 22, height: 22)
                    .background(
                        ZStack {
                            Circle().fill(LinearGradient(
                                colors: [AppColors.primaryLight, AppColors.primaryDark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            Circle().strokeBorder(
                                colorScheme == .dark ? AppColors.darkSurface : Color.white,
                                lineWidth: 1.5
                            )
                        }
                    )
                    .offset(x: CGFloat(i) * 14.0)
            }
            if extra > 0 {
                Text("+\(extra)")
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w700,
                        color: AppGlass.of(colorScheme).ink2
                    ))
                    // Isi lingkaran hanya 19 (22 dikurangi garis tepi 1,5 di tiap sisi): "+20" ke atas
                    // mengecil secukupnya, tidak menimpa garis tepi (FittedBox scaleDown di Flutter).
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: 19, height: 19)
                    .frame(width: 22, height: 22)
                    .background(
                        ZStack {
                            Circle().fill(colorScheme == .dark ? Color.white.withValues(alpha: 0.12) : AppColors.grey300)
                            Circle().strokeBorder(colorScheme == .dark ? AppColors.darkSurface : Color.white, lineWidth: 1.5)
                        }
                    )
                    .offset(x: CGFloat(show.count) * 14.0)
            }
        }
        .frame(width: spacerWidth, height: 22, alignment: .topLeading)
        .clipped()
    }
}

private struct TaskCardMaxWidth: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
        return CGSize(width: min(size.width, maxWidth), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}

private struct TaskCardAnimatedSize<Content: View>: View {
    let animation: Animation
    @ViewBuilder let content: () -> Content
    @State private var height: CGFloat?

    var body: some View {
        content()
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                if height == nil {
                    height = newHeight
                } else if height != newHeight {
                    withAnimation(animation) { height = newHeight }
                }
            }
            .frame(height: height, alignment: .top)
            .frame(maxWidth: .infinity, alignment: .top)
            .clipped()
    }
}

private enum TaskCardPopupMenu {
    static func show(anchor: CGRect, items: [PopupMenuItemData<String>], radius: CGFloat) async -> String? {
        let result = await Presenter.showFullScreen(transition: .opacity, duration: 0.15) {
            TaskCardPopupMenuOverlay(anchor: anchor, items: items, radius: radius)
        }
        return result as? String
    }
}

private struct TaskCardPopupMenuOverlay: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenPadding) private var screenPadding
    let anchor: CGRect
    let items: [PopupMenuItemData<String>]
    let radius: CGFloat
    @State private var menuSize: CGSize = .zero

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        GeometryReader { proxy in
            let screen = proxy.frame(in: .global)
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { modal?.pop() }
                TaskCardMenuWidth(step: 56, minWidth: 112, maxWidth: 280) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            Button {
                                modal?.pop(item.value)
                            } label: {
                                item.content
                                    .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: scheme.onSurface))
                                    .padding(.horizontal, 12)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableStyle(pressedOpacity: 0.08, pressedColor: scheme.onSurface))
                            .disabled(!item.enabled)
                            .opacity(item.enabled ? 1 : 0.38)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .background(RoundedRectangle(cornerRadius: radius).fill(AppGlass.of(colorScheme).menu))
                .clipShape(RoundedRectangle(cornerRadius: radius))
                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { menuSize = $0 }
                .offset(position(screen: screen))
            }
        }
        .ignoresSafeArea()
    }

    private func position(screen: CGRect) -> CGSize {
        var x = anchor.maxX - menuSize.width
        var y = anchor.minY
        x = min(max(screenPadding.leading + 8, x), screen.width - screenPadding.trailing - menuSize.width - 8)
        y = min(max(screenPadding.top + 8, y), screen.height - screenPadding.bottom - menuSize.height - 8)
        return CGSize(width: x - screen.minX, height: y - screen.minY)
    }
}

private struct TaskCardMenuWidth: Layout {
    let step: CGFloat
    let minWidth: CGFloat
    let maxWidth: CGFloat

    private func width(_ child: LayoutSubview) -> CGFloat {
        let ideal = child.sizeThatFits(.unspecified).width
        let stepped = (ideal / step).rounded(.up) * step
        return min(max(stepped, minWidth), maxWidth)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let w = width(child)
        let size = child.sizeThatFits(ProposedViewSize(width: w, height: nil))
        return CGSize(width: w, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}
