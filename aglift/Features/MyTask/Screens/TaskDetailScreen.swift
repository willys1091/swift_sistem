import SwiftUI
import UIKit

struct TaskDetailScreen: View {
    let taskId: Int
    var initialTask: TaskModel? = nil

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.safeBottom) private var safeBottom

    @State private var didInit = false
    @State private var commentText = ""
    @State private var noteText = ""
    @FocusState private var commentFocused: Bool
    @State private var showCommentInput = false
    @State private var showNoteInput = false

    @State private var tabIndex = 0
    @State private var fabTab = 0
    @State private var tabValue: CGFloat = 0
    @State private var tabAnimationTarget: Int?
    @State private var pagerPosition = ScrollPosition(x: 0)
    @State private var visitedTabs: Set<Int> = [0]
    @State private var liveTabs: Set<Int> = [0]
    @State private var warp: TabWarp?

    @State private var detailPosition = ScrollPosition(edge: .top)
    @State private var subTaskPosition = ScrollPosition(edge: .top)
    @State private var filesPosition = ScrollPosition(edge: .top)
    @State private var detailOffset: CGFloat = 0
    @State private var subTaskOffset: CGFloat = 0
    @State private var filesOffset: CGFloat = 0

    @State private var changingStatus = false
    @State private var lastTask = TaskDetailLastTask()

    static let tabSubTasks = 1
    static let tabActivity = 2
    static let tabFiles = 3

    init(taskId: Int, initialTask: TaskModel? = nil, initialTab: Int = 0) {
        self.taskId = taskId
        self.initialTask = initialTask
        _tabIndex = State(initialValue: initialTab)
        _fabTab = State(initialValue: initialTab)
        _tabValue = State(initialValue: CGFloat(initialTab))
        _pagerPosition = State(initialValue: ScrollPosition(x: CGFloat(initialTab) * UIScreen.main.bounds.width))
        _visitedTabs = State(initialValue: [initialTab])
        _liveTabs = State(initialValue: [initialTab])
    }

    static func parseHexColor(_ hex: String) -> Color {
        var clean = hex
        if let range = clean.range(of: "#") { clean.removeSubrange(range) }
        let source = (clean.count == 6 ? "FF\(clean)" : clean).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(source, radix: 16) else { return AppColors.primary }
        return Color(hex: UInt32(truncatingIfNeeded: value))
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let task = resolvedTask()

        Group {
            if provider.isLoadingDetail && task == nil {
                loadingScaffold(isDark: isDark)
            } else if let task {
                detailScaffold(task: task, isDark: isDark)
            } else {
                errorScaffold(isDark: isDark)
            }
        }
        .onAppear {
            guard !didInit else { return }
            didInit = true
            Task { await provider.fetchTaskDetail(taskId) }
            Task { await provider.fetchBoardColumns() }
            #if DEBUG
            if let tab = DebugLaunch.consumeInt("AGLIFT_TASK_TAB") {
                DebugLaunch.after(1.5) { animateToTab(tab) }
            }
            switch DebugLaunch.consume("AGLIFT_TASK_INPUT") {
            case "note":
                DebugLaunch.after(3.0) { showNoteInput = true }
            case "comment":
                DebugLaunch.after(3.0) {
                    showCommentInput = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(100))
                        commentFocused = true
                    }
                }
            default: break
            }
            #endif
        }
    }

    private func resolvedTask() -> TaskModel? {
        let current = provider.currentTask
        if current?.id == taskId { lastTask.task = current }
        return lastTask.task ?? initialTask
    }

    private func refresh() async {
        let mounted = AppRouter.shared.mountedCheck()
        await provider.fetchTaskDetail(taskId)
        guard mounted() else { return }
        if let err = provider.detailError {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(err).style(nil)
            })
        }
    }

    private func plainAppBar(isDark: Bool) -> some View {
        MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: { EmptyView() },
            leading: {
                IconButtonView(
                    icon: Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                    onPressed: { AppRouter.shared.pop() }
                )
            }
        )
    }

    private func loadingScaffold(isDark: Bool) -> some View {
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { plainAppBar(isDark: isDark) },
            body: {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        )
    }

    private func errorScaffold(isDark: Bool) -> some View {
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { plainAppBar(isDark: isDark) },
            body: {
                VStack(alignment: .center, spacing: 0) {
                    Icon(Icons.error_outline_rounded, size: 48, color: AppColors.textDisabled)
                    Spacer().frame(height: 12)
                    Text(provider.detailError ?? L10n.taskNotFound)
                        .style(TextStyle(color: AppGlass.of(colorScheme).ink2))
                    TextButtonView(onPressed: {
                        Task { await provider.fetchTaskDetail(taskId) }
                    }) {
                        Text(L10n.retry).style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        )
    }

    private func detailScaffold(task: TaskModel, isDark: Bool) -> some View {
        let priorityColor = PriorityUtils.colorOf(task.priority)
        let onActivity = fabTab == 2
        let access = AccessRules(perm: perm, entity: entityProvider)
        let locked = task.isContentLocked
        let canAddNote = access.canAddNote(task) && !locked
        let canAddComment = access.canAddComment(task) && !locked
        let canChangeStatus = task.canChangeStatus ?? perm.can(AppPermissions.changeStatus)
        let canEditTask = task.canEdit ?? perm.can(AppPermissions.editTasks)
        let showFab = onActivity && !(showCommentInput || showNoteInput) && (canAddNote || canAddComment)

        return Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                appBar(task: task, priorityColor: priorityColor, isDark: isDark, canEdit: canEditTask)
            },
            body: {
                bodyStack(task: task, isDark: isDark, canChangeStatus: canChangeStatus, canAddNote: canAddNote, canAddComment: canAddComment)
            },
            floatingActionButton: {
                ZStack {
                    if showFab {
                        activityFabs(canAddNote: canAddNote, canAddComment: canAddComment)
                            .transition(.scale)
                    }
                }
                .animation(.flutterEaseIn(0.2), value: showFab)
            }
        )
    }

    private func activityFabs(canAddNote: Bool, canAddComment: Bool) -> some View {
        VStack(alignment: .center, spacing: 0) {
            if canAddNote {
                TaskFab(size: 40, radius: 12, color: AppColors.teal, tooltip: L10n.taskNotes, onPressed: {
                    showNoteInput = true
                }) {
                    Icon(Icons.sticky_note_2_rounded, size: 18, color: Colors.white)
                }
                .frame(width: 48, height: 48)
                Spacer().frame(height: 8)
            }
            if canAddComment {
                TaskFab(size: 56, radius: 16, color: AppColors.primary, tooltip: L10n.taskComments, onPressed: {
                    showCommentInput = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(100))
                        commentFocused = true
                    }
                }) {
                    Icon(Icons.comment_rounded, size: 24, color: Colors.white)
                }
            }
        }
    }

    private func appBar(task: TaskModel, priorityColor: Color, isDark: Bool, canEdit: Bool) -> some View {
        let labels = [L10n.tabDetail, L10n.tabSubTasks, L10n.tabActivity, L10n.tabFiles]
        return MaterialAppBar(
            backgroundColor: Colors.transparent,
            toolbarHeight: 52,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                HStack(alignment: .center, spacing: 0) {
                    Circle()
                        .fill(priorityColor)
                        .frame(width: 10, height: 10)
                    Spacer().frame(width: 8)
                    Text(task.taskShortCode ?? L10n.taskDetailFallbackTitle)
                        .style(TextStyle(
                            fontSize: AppFontSize.title,
                            fontWeight: .w700,
                            color: isDark ? Colors.white : AppColors.textPrimary
                        ))
                }
            },
            leading: {
                IconButtonView(
                    icon: Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                    onPressed: { AppRouter.shared.pop() }
                )
            },
            actions: {
                if canEdit {
                    IconButtonView(
                        icon: Icons.edit_rounded,
                        size: 20,
                        color: isDark ? Colors.white70 : AppColors.textSecondary,
                        tooltip: L10n.editTaskSheetTitle,
                        onPressed: {
                            Task {
                                let saved = await showEditTaskSheet(task)
                                if saved {}
                            }
                        }
                    )
                }
            },
            bottom: {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(LinearGradient(
                            stops: TaskDetailScreen.flutterGradientStops(
                                [
                                    Colors.transparent,
                                    priorityColor.withValues(alpha: 0.35),
                                    priorityColor.withValues(alpha: 0.55),
                                    priorityColor.withValues(alpha: 0.35),
                                    Colors.transparent,
                                ],
                                [0.0, 0.25, 0.5, 0.75, 1.0]
                            ),
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(height: 1.5)
                    // Tab bar segmented; 4 + 40 + 4.5 = tinggi baris tab sebelumnya (48.5).
                    SegmentedTabBar(
                        labels: labels,
                        tabValue: warp?.barValue(pagerValue: tabValue) ?? tabValue,
                        warp: warp,
                        padding: EdgeInsets.fromLTRB(16, 4, 16, 4.5),
                        onTap: { i in animateToTab(i) }
                    )
                }
            }
        )
    }

    static func flutterGradientStops(_ colors: [Color], _ stops: [CGFloat]) -> [Gradient.Stop] {
        func rgba(_ c: Color) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
            return (r, g, b, a)
        }
        let comps = colors.map(rgba)
        let subdivisions = 8
        var result: [Gradient.Stop] = []
        for k in 0..<(comps.count - 1) {
            let a = comps[k]
            let b = comps[k + 1]
            for j in 0..<subdivisions {
                let t = CGFloat(j) / CGFloat(subdivisions)
                let color = Color(
                    .sRGB,
                    red: Double(a.0 + (b.0 - a.0) * t),
                    green: Double(a.1 + (b.1 - a.1) * t),
                    blue: Double(a.2 + (b.2 - a.2) * t),
                    opacity: Double(a.3 + (b.3 - a.3) * t)
                )
                result.append(Gradient.Stop(color: color, location: stops[k] + (stops[k + 1] - stops[k]) * t))
            }
        }
        if let last = comps.last, let lastStop = stops.last {
            result.append(Gradient.Stop(
                color: Color(.sRGB, red: Double(last.0), green: Double(last.1), blue: Double(last.2), opacity: Double(last.3)),
                location: lastStop
            ))
        }
        return result
    }

    private func bodyStack(task: TaskModel, isDark: Bool, canChangeStatus: Bool, canAddNote: Bool, canAddComment: Bool) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let onActivity = fabTab == 2
            ZStack(alignment: .topLeading) {
                pager(task: task, isDark: isDark, canChangeStatus: canChangeStatus, width: width, height: height)

                scrollToTopButton()

                if onActivity && showNoteInput && canAddNote {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        TaskNoteInput(
                            text: $noteText,
                            isSubmitting: provider.isSubmittingNote,
                            isDark: isDark,
                            onSubmit: { Task { await submitNote(task.id) } },
                            onCancel: {
                                showNoteInput = false
                                noteText = ""
                            }
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if onActivity && showCommentInput && canAddComment {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        TaskCommentInput(
                            text: $commentText,
                            focusNode: $commentFocused,
                            isSubmitting: provider.isSubmittingComment,
                            isDark: isDark,
                            onSubmit: { Task { await submitComment(task.id) } },
                            onCancel: {
                                showCommentInput = false
                                commentText = ""
                                commentFocused = false
                            }
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: width, height: height, alignment: .topLeading)
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func scrollToTopButton() -> some View {
        let activeOffset: CGFloat? = tabIndex == 0
            ? detailOffset
            : tabIndex == 1
                ? subTaskOffset
                : tabIndex == 3
                    ? filesOffset
                    : nil
        let canShow = activeOffset != nil && liveTabs.contains(tabIndex) && activeOffset! > 200
        let index = tabIndex
        return ZStack {
            Circle()
                .fill(AppColors.primary)
                .boxShadow(color: Color(hex: 0x590B5FCC), blurRadius: 12, offset: .offset(0, 4))
            Icon(Icons.keyboard_arrow_up_rounded, size: 22, color: Colors.white)
        }
        .frame(width: 40, height: 40)
        .contentShape(Circle())
        .pressable {
            withAnimation(.flutterEaseOut(0.4)) {
                switch index {
                case 0: detailPosition.scrollTo(edge: .top)
                case 1: subTaskPosition.scrollTo(edge: .top)
                case 3: filesPosition.scrollTo(edge: .top)
                default: break
                }
            }
        }
        .opacity(canShow ? 1 : 0)
        .animation(.linear(duration: 0.2), value: canShow)
        .allowsHitTesting(canShow)
        .padding(.trailing, 16)
        .padding(.bottom, safeBottom + 80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    private func pager(task: TaskModel, isDark: Bool, canChangeStatus: Bool, width: CGFloat, height: CGFloat) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    Group {
                        if liveTabs.contains(i) {
                            page(i, task: task, isDark: isDark, canChangeStatus: canChangeStatus)
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: width, height: height)
                    .opacity(warp?.slot == i ? 0 : 1)
                    .offset(x: warp?.from == i ? CGFloat(warp!.slot - i) * width : 0)
                    .zIndex(warp?.from == i ? 1 : 0)
                }
            }
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition($pagerPosition)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.x + geo.contentInsets.leading
        } action: { _, x in
            handlePagerScroll(x: x, width: width)
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle { settlePager() }
        }
        .onAppear {
            pagerPosition.scrollTo(x: CGFloat(tabIndex) * width)
        }
        .onChange(of: width) { _, newWidth in
            pagerPosition.scrollTo(x: CGFloat(tabIndex) * newWidth)
        }
    }

    @ViewBuilder
    private func page(_ i: Int, task: TaskModel, isDark: Bool, canChangeStatus: Bool) -> some View {
        switch i {
        case 0:
            detailTab(task: task, isDark: isDark, canChangeStatus: canChangeStatus)
        case 1:
            SubTaskSection(
                taskId: task.id,
                isDark: isDark,
                builder: { header, body in
                    AnyView(SubTaskTabLayout(
                        header: header,
                        content: body,
                        position: $subTaskPosition,
                        offset: $subTaskOffset,
                        onRefresh: { await refresh() }
                    ))
                }
            )
        case 2:
            ActivityTabBody(
                provider: provider,
                isDark: isDark,
                taskId: task.id,
                onRefresh: { await refresh() }
            )
        default:
            FilesTab(
                taskId: task.id,
                isDark: isDark,
                scrollPosition: $filesPosition,
                offset: $filesOffset
            )
        }
    }

    private func isVisible(_ i: Int, value: CGFloat, width: CGFloat) -> Bool {
        abs(value - CGFloat(i)) * width < width - 0.5
    }

    private func updateLiveTabs(value: CGFloat, width: CGFloat) {
        var live: Set<Int> = []
        for i in 0..<4 where isVisible(i, value: value, width: width) {
            let shown = warp?.slot == i ? warp!.from : i
            live.insert(shown)
            if tabAnimationTarget == nil || tabAnimationTarget == i {
                visitedTabs.insert(shown)
            }
        }
        for i in [2, 3] where visitedTabs.contains(i) {
            live.insert(i)
        }
        if live == liveTabs { return }
        let dropped = liveTabs.subtracting(live)
        if dropped.contains(0) {
            detailOffset = 0
            detailPosition = ScrollPosition(edge: .top)
        }
        if dropped.contains(1) {
            subTaskOffset = 0
            subTaskPosition = ScrollPosition(edge: .top)
        }
        liveTabs = live
    }

    private func handlePagerScroll(x: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let value = x / width
        tabValue = value
        updateLiveTabs(value: value, width: width)
        if let w = warp, !w.launched {
            if abs(value - CGFloat(w.slot)) < 0.001 {
                warp?.launched = true
                DispatchQueue.main.async {
                    withAnimation(.flutterEase(0.3)) {
                        pagerPosition.scrollTo(x: CGFloat(w.target) * width)
                    }
                }
            }
            return
        }
        if let target = tabAnimationTarget {
            if abs(value - CGFloat(target)) < 0.001 {
                tabAnimationTarget = nil
                fabTab = target
                if warp != nil {
                    warp = nil
                    updateLiveTabs(value: value, width: width)
                }
            }
            return
        }
        if abs(value - CGFloat(tabIndex)) > 1.0 {
            tabIndex = min(max(Int(value.rounded()), 0), 3)
            fabTab = tabIndex
        }
    }

    private func settlePager() {
        guard tabAnimationTarget == nil else { return }
        let idx = min(max(Int(tabValue.rounded()), 0), 3)
        if idx != tabIndex { tabIndex = idx }
        if fabTab != tabIndex { fabTab = tabIndex }
    }

    private func animateToTab(_ i: Int) {
        guard i != tabIndex || abs(tabValue - CGFloat(i)) > 0.001 else { return }
        let from = tabIndex
        tabIndex = i
        tabAnimationTarget = i
        if abs(i - from) > 1 {
            let slot = i > from ? i - 1 : i + 1
            warp = TabWarp(from: from, slot: slot, target: i, launched: false)
            var jump = Transaction()
            jump.disablesAnimations = true
            withTransaction(jump) {
                pagerPosition.scrollTo(x: CGFloat(slot) * pagerWidth)
            }
        } else {
            withAnimation(.flutterEase(0.3)) {
                pagerPosition.scrollTo(x: CGFloat(i) * pagerWidth)
            }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            if tabAnimationTarget == i {
                tabAnimationTarget = nil
                fabTab = i
                if let w = warp {
                    if !w.launched { pagerPosition.scrollTo(x: CGFloat(w.target) * pagerWidth) }
                    warp = nil
                    updateLiveTabs(value: tabValue, width: pagerWidth)
                }
            }
        }
    }

    private var pagerWidth: CGFloat {
        let width = UIScreen.main.bounds.width
        return width
    }

    private func detailTab(task: TaskModel, isDark: Bool, canChangeStatus: Bool) -> some View {
        let priorityColor = PriorityUtils.colorOf(task.priority)
        return CenteredRefreshIndicator(onRefresh: { await refresh() }) {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    buildHeader(task, priorityColor: priorityColor, canChangeStatus: canChangeStatus, isDark: isDark)
                    Spacer().frame(height: 16)
                    buildInfoSection(task, isDark: isDark)
                    if let description = task.description, !htmlToPlainText(description).isEmpty {
                        Spacer().frame(height: 16)
                        buildDescription(description, isDark: isDark)
                    }
                    if !task.members.isEmpty {
                        Spacer().frame(height: 20)
                        buildMembers(task, isDark: isDark)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.fromLTRB(16, 20, 16, 100))
            }
            .scrollPosition($detailPosition)
            .trackScrollOffset($detailOffset)
        }
    }

    private func buildHeading(_ task: TaskModel, isDark: Bool) -> some View {
        Text(task.heading)
            .style(TextStyle(
                fontSize: AppFontSize.display,
                fontWeight: .w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
                height: 1.3,
                decoration: task.isCompleted ? .lineThrough : nil,
                decorationColor: AppColors.textDisabled
            ))
    }

    private func buildHeader(_ task: TaskModel, priorityColor: Color, canChangeStatus: Bool, isDark: Bool) -> some View {
        let completed = task.isContentLocked
        return GlassSurface(padding: .all(16), width: .infinity) {
            VStack(alignment: .leading, spacing: 0) {
                buildHeading(task, isDark: isDark)
                Spacer().frame(height: 12)
                buildBadges(task, priorityColor: priorityColor, status: StatusDropdownBadge(
                    task: task,
                    columns: provider.boardColumns,
                    provider: provider,
                    canChange: canChangeStatus && !completed
                ))
                if completed {
                    Spacer().frame(height: 14)
                    buildCompletedBar(task, canChangeStatus: canChangeStatus)
                } else if canChangeStatus {
                    Spacer().frame(height: 14)
                    buildCompleteAction(task)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func buildCompleteAction(_ task: TaskModel) -> some View {
        let access = AccessRules(perm: perm, entity: entityProvider)
        let filesVisible = access.canViewAllTaskFiles
        let filesKnown = filesVisible && provider.hasLoadedFilesFor(task.id)
        let subTasksKnown = provider.hasLoadedSubTasksFor(task.id)
        let checking = provider.isLoadingDependencyFor(task)
            || (filesVisible && !filesKnown && provider.isLoadingFilesFor(task.id))
            || (!subTasksKnown && provider.isLoadingSubTasksFor(task.id))
        let requirements = TaskRequirements.of(
            task,
            dependency: provider.dependencyOf(task),
            files: filesKnown ? provider.filesFor(task.id) : nil,
            subTasks: subTasksKnown ? provider.subTasksFor(task.id) : nil
        )
        let completedColumn = TaskDetailScreen.columnWithSlug(provider.boardColumns, "completed")
        let ready = requirements.isEmpty && !checking && completedColumn != nil
        let onComplete: (() -> Void)? = ready ? {
            if let completedColumn { Task { await changeStatus(task, completedColumn) } }
        } : nil

        return Wrap(spacing: 10, runSpacing: 10) {
            CapsuleKey(
                icon: Icons.check_rounded,
                label: L10n.taskMarkComplete,
                onPressed: onComplete,
                tone: .success,
                enabled: ready,
                loading: changingStatus,
                tooltip: requirements.isEmpty ? nil : L10n.taskRequirementsFirst
            )
            if !requirements.isEmpty {
                RequirementList(label: L10n.taskRequirementsLabel) {
                    ForEach(Array(requirements.enumerated()), id: \.offset) { _, requirement in
                        buildRequirementChip(task, requirement)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func buildRequirementChip(_ task: TaskModel, _ requirement: TaskRequirement) -> some View {
        switch requirement.kind {
        case .dependency:
            RequirementChip(
                icon: Icons.link_rounded,
                label: L10n.taskRequirementDependency(requirement.dependencyTitle ?? ""),
                onTap: { Task { await openDependency(task) } }
            )
        case .file:
            RequirementChip(
                icon: Icons.attach_file_rounded,
                label: L10n.taskRequirementFile,
                onTap: { animateToTab(TaskDetailScreen.tabFiles) }
            )
        case .subTasks:
            RequirementChip(
                icon: Icons.format_list_bulleted_rounded,
                label: L10n.taskRequirementSubTasks(requirement.done, requirement.total),
                onTap: { animateToTab(TaskDetailScreen.tabSubTasks) }
            )
        }
    }

    private func buildCompletedBar(_ task: TaskModel, canChangeStatus: Bool) -> some View {
        let completedAt = task.completedAt
        let reopenColumn = TaskDetailScreen.reopenColumn(provider.boardColumns)
        let canReopen = canChangeStatus && reopenColumn != nil
        let onReopen: (() -> Void)? = canReopen ? {
            if let reopenColumn { Task { await changeStatus(task, reopenColumn) } }
        } : nil
        return CompletedBar(
            title: completedAt.map { L10n.taskCompletedOn(AppDateFormatter.fromDateTime($0)) } ?? L10n.taskCompletedTitle,
            note: L10n.taskCompletedLockNote,
            actionLabel: canReopen ? L10n.taskReopen : nil,
            onAction: onReopen,
            loading: changingStatus
        )
    }

    private static func columnWithSlug(_ columns: [BoardColumnModel], _ slug: String) -> BoardColumnModel? {
        columns.first { $0.slug == slug }
    }

    private static func reopenColumn(_ columns: [BoardColumnModel]) -> BoardColumnModel? {
        columnWithSlug(columns, "incomplete") ?? columns.first { $0.slug != "completed" }
    }

    private func changeStatus(_ task: TaskModel, _ column: BoardColumnModel) async {
        if changingStatus { return }
        let mounted = AppRouter.shared.mountedCheck()
        changingStatus = true
        HapticFeedback.mediumImpact()

        let (ok, err) = await provider.updateTaskStatus(task.id, column.id)
        guard mounted() else { return }
        changingStatus = false
        if ok { return }

        ScaffoldMessenger.shared.showSnackBar(SnackBar(
            backgroundColor: AppColors.errorStrong,
            behavior: .floating,
            duration: 2
        ) {
            Text(err ?? L10n.taskStatusChangeFailed).style(nil)
        })
        if column.slug == "completed" {
            Task { await provider.refreshCompletionRequirements(task) }
        }
    }

    private func openDependency(_ task: TaskModel) async {
        guard let dependency = provider.dependencyOf(task) else { return }
        let mounted = AppRouter.shared.mountedCheck()
        await AppRouter.shared.pushForResult(TaskDetailScreen(taskId: dependency.id, initialTask: dependency))
        guard mounted() else { return }
        Task { await provider.fetchTaskDetail(taskId) }
    }

    private func buildBadges(_ task: TaskModel, priorityColor: Color, status: StatusDropdownBadge) -> some View {
        let priorityLabel: String = {
            switch task.priority.lowercased() {
            case "low": return L10n.priorityLow
            case "medium": return L10n.priorityMedium
            case "high": return L10n.priorityHigh
            default: return PriorityUtils.labelOf(task.priority)
            }
        }()
        return Wrap(spacing: 8, runSpacing: 8) {
            status
            TaskDetailBadge(
                label: priorityLabel,
                color: priorityColor,
                icon: PriorityUtils.iconOf(task.priority)
            )
            if let projectName = task.projectName {
                TaskDetailBadge(
                    label: projectName,
                    color: AppColors.primary,
                    icon: Icons.folder_rounded
                )
            }
            if let categoryName = task.categoryName {
                TaskDetailBadge(
                    label: categoryName,
                    color: AppColors.teal,
                    icon: Icons.category_rounded
                )
            }
            ForEach(Array(task.labels.enumerated()), id: \.offset) { _, label in
                TaskDetailBadge(
                    label: label.labelName,
                    color: TaskDetailScreen.parseHexColor(label.color),
                    icon: Icons.sell_rounded
                )
            }
            if task.isPrivate {
                TaskDetailBadge(
                    label: L10n.taskIsPrivate,
                    color: AppGlass.of(colorScheme).ink2,
                    icon: Icons.lock_rounded
                )
            }
            if task.billable {
                TaskDetailBadge(
                    label: L10n.taskIsBillable,
                    color: Color(hex: 0xFF4CAF50),
                    icon: Icons.attach_money_rounded
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func buildInfoSection(_ task: TaskModel, isDark: Bool) -> some View {
        let rows = infoRows(task, isDark: isDark)

        if !rows.isEmpty {
            GlassSurface(borderRadius: .circular(14)) {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                        if i > 0 {
                            FDivider(height: 1, indent: 44)
                        }
                        row
                    }
                }
            }
        }
    }

    private func infoRows(_ task: TaskModel, isDark: Bool) -> [AnyView] {
        var rows: [AnyView] = []

        if let start = task.startDateTime {
            rows.append(AnyView(TaskInfoRow(
                icon: Icons.play_circle_outline_rounded,
                label: L10n.taskStart,
                value: AppDateFormatter.fromDateTime(start),
                isDark: isDark
            )))
        }
        if let due = task.dueDateTime {
            rows.append(AnyView(TaskInfoRow(
                icon: Icons.event_rounded,
                label: L10n.taskDeadline,
                value: AppDateFormatter.fromDateTime(due),
                isDark: isDark,
                // Tugas yang sudah selesai tidak lagi ditandai "Hari ini" (isOverdue sudah
                // mengecualikannya sendiri) — sama dengan kartu tugas.
                valueColor: task.isDueToday && !task.isCompleted
                    ? Color(hex: 0xFFF57C00)
                    : task.isOverdue
                        ? AppColors.error
                        : nil,
                trailing: task.isDueToday && !task.isCompleted
                    ? AnyView(TaskTodayBadge())
                    : task.isOverdue
                        ? AnyView(TaskOverdueBadge())
                        : nil
            )))
        }
        if (task.estimateHours ?? 0) > 0 || (task.estimateMinutes ?? 0) > 0 {
            let h = task.estimateHours ?? 0
            let m = task.estimateMinutes ?? 0
            var parts: [String] = []
            if h > 0 { parts.append(L10n.taskEstimateHours(h)) }
            if m > 0 { parts.append(L10n.taskEstimateMinutes(m)) }
            rows.append(AnyView(TaskInfoRow(
                icon: Icons.timer_outlined,
                label: L10n.taskEstimate,
                value: parts.joined(separator: " "),
                isDark: isDark
            )))
        }
        if let milestoneName = task.milestoneName {
            rows.append(AnyView(TaskInfoRow(
                icon: Icons.flag_outlined,
                label: L10n.taskMilestone,
                value: milestoneName,
                isDark: isDark
            )))
        }
        if let createdAt = task.createdAt {
            rows.append(AnyView(TaskInfoRow(
                icon: Icons.history_rounded,
                label: L10n.taskCreatedAt,
                value: AppDateFormatter.fromDateTime(createdAt),
                isDark: isDark
            )))
        }
        if task.isCompleted, let completedAt = task.completedAt {
            rows.append(AnyView(TaskInfoRow(
                icon: Icons.check_circle_rounded,
                label: L10n.taskCompletedAt,
                value: AppDateFormatter.fromDateTime(completedAt),
                isDark: isDark,
                valueColor: task.isCompletedOnTime ? AppColors.success : Color(hex: 0xFFF57C00),
                trailing: task.isCompletedOnTime
                    ? AnyView(TaskStatusBadge(label: L10n.taskCompletedOnTime, color: AppColors.success))
                    : task.isCompletedLate
                        ? AnyView(TaskStatusBadge(label: L10n.taskCompletedLate, color: Color(hex: 0xFFF57C00)))
                        : nil
            )))
        }
        return rows
    }

    private func buildDescription(_ description: String, isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            TaskSectionLabel(label: L10n.taskDescription, isDark: isDark)
            Spacer().frame(height: 8)
            GlassSurface(padding: .all(14), width: .infinity, borderRadius: .circular(14)) {
                HtmlText(description, style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? Colors.white.withValues(alpha: 0.82) : AppColors.textPrimary,
                    height: 1.65
                ), linkColor: isDark ? AppColors.primaryLight : AppColors.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func buildMembers(_ task: TaskModel, isDark: Bool) -> some View {
        let divColor = AppGlass.of(colorScheme).sep

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                Icon(Icons.people_outline_rounded, size: 15, color: AppGlass.of(colorScheme).ink2)
                Spacer().frame(width: 6)
                Text(L10n.taskMembers)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w700,
                        color: isDark ? Colors.white.withValues(alpha: 0.7) : AppGlass.of(colorScheme).ink2,
                        letterSpacing: 0.3
                    ))
                Spacer().frame(width: 6)
                Text("\(task.members.count)")
                    .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
                    .padding(.symmetric(horizontal: 6, vertical: 2))
                    .background(RoundedRectangle(cornerRadius: 10).fill(AppColors.primary.withValues(alpha: 0.12)))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 10)
            GlassSurface(borderRadius: .circular(14)) {
                VStack(spacing: 0) {
                    ForEach(Array(task.members.enumerated()), id: \.offset) { i, m in
                        VStack(spacing: 0) {
                            if i > 0 {
                                FDivider(height: 1, color: divColor)
                            }
                            TaskMemberTile(member: m, isDark: isDark)
                        }
                    }
                }
            }
        }
    }

    private func submitComment(_ taskId: Int) async {
        let text = commentText.trimmed
        if text.isEmpty { return }
        let ok = await provider.addComment(taskId, text)
        if ok {
            commentText = ""
            showCommentInput = false
            commentFocused = false
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.successStrong,
                behavior: .floating,
                duration: 2
            ) {
                Text(L10n.taskCommentAdded).style(nil)
            })
        } else {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(provider.actionError ?? L10n.taskCommentFailed).style(nil)
            })
        }
    }

    private func submitNote(_ taskId: Int) async {
        let text = noteText.trimmed
        if text.isEmpty || provider.isSubmittingNote { return }
        let mounted = AppRouter.shared.mountedCheck()
        let ok = await provider.addTaskNote(taskId, text)
        guard mounted() else { return }
        if ok {
            noteText = ""
            showNoteInput = false
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.successStrong,
                behavior: .floating,
                duration: 2
            ) {
                Text(L10n.taskNoteAdded).style(nil)
            })
        } else {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(provider.actionError ?? L10n.taskNoteFailed).style(nil)
            })
        }
    }
}

private final class TaskDetailLastTask {
    var task: TaskModel?
}

private struct TaskFab<Content: View>: View {
    let size: CGFloat
    let radius: CGFloat
    let color: Color
    var tooltip: String? = nil
    let onPressed: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        if let tooltip {
            MaterialTooltip(message: tooltip) { core }
        } else {
            core
        }
    }

    private var core: some View {
        TaskFabCore(size: size, radius: radius, color: color, onPressed: onPressed, content: content)
    }
}

private struct TaskFabCore<Content: View>: View {
    @Environment(\.tooltipGate) private var tooltipGate
    let size: CGFloat
    let radius: CGFloat
    let color: Color
    let onPressed: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        Button {
            if tooltipGate?.consumeTap() == true { return }
            onPressed()
        } label: {
            content()
                .frame(width: size, height: size)
                .background(
                    shape
                        .fill(color)
                        .taskElevation6()
                )
                .contentShape(shape)
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: Colors.white, radius: radius))
    }
}

private extension View {
    func taskElevation6() -> some View {
        self
            .shadow(color: Color.black.withValues(alpha: 0.2), radius: 2.5, x: 0, y: 1.5)
            .shadow(color: Color.black.withValues(alpha: 0.12), radius: 4, x: 0, y: 3)
    }
}

private struct SubTaskTabLayout: View {
    let header: AnyView
    let content: AnyView
    @Binding var position: ScrollPosition
    @Binding var offset: CGFloat
    let onRefresh: () async -> Void

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            header
            CenteredRefreshIndicator(onRefresh: { await onRefresh() }) {
                ScrollView(.vertical) {
                    content
                        .padding(.fromLTRB(16, 8, 16, 100))
                }
                .scrollPosition($position)
                .trackScrollOffset($offset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct StatusDropdownBadge: View {
    let task: TaskModel
    let columns: [BoardColumnModel]
    let provider: MyTaskViewModel
    let canChange: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var loading = false
    @State private var frame: CGRect = .zero
    @State private var life = BadgeLife()

    private func select(_ colId: Int) async {
        if colId == task.boardColumnId || loading { return }
        loading = true
        HapticFeedback.mediumImpact()

        let token = life
        let mounted = AppRouter.shared.mountedCheck()
        let (ok, err) = await provider.updateTaskStatus(task.id, colId)
        guard token.alive, mounted() else { return }
        loading = false

        if !ok {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating,
                duration: 2
            ) {
                Text(err ?? L10n.taskStatusChangeFailed).style(nil)
            })
        }
    }

    private func openDropdown() async {
        if loading || columns.isEmpty { return }
        let isDark = colorScheme == .dark
        let anchor = frame
        if anchor == .zero { return }

        let selected = await StatusMenu.show(
            anchor: anchor,
            columns: columns,
            activeId: task.boardColumnId,
            isDark: isDark
        )

        if let selected {
            Task { await select(selected) }
        }
    }

    var body: some View {
        badgeContent
            .onAppear {
                life.alive = true
                life.routeId = AppRouter.shared.path.last?.id
            }
            .onDisappear {
                if AppRouter.shared.path.last?.id == life.routeId { life.alive = false }
            }
    }

    private var badgeContent: some View {
        let fallbackCol: BoardColumnModel? = task.boardColumnId != nil
            ? columns.first(where: { $0.id == task.boardColumnId })
            : nil
        let slug = task.boardColumnSlug ?? fallbackCol?.slug
        let color = PriorityUtils.statusColorOf(slug)
        let name = PriorityUtils.columnLabel(task.boardColumnName ?? fallbackCol?.name ?? "—")
        let tappable = canChange && !columns.isEmpty
        let glass = AppGlass.of(colorScheme)
        let onPressed: (() -> Void)? = tappable ? { Task { await openDropdown() } } : nil

        return CapsuleKey(
            icon: Icons.radio_button_checked_rounded,
            label: name,
            onPressed: onPressed,
            colors: CapsuleColors(
                ink: glass.chipInk(color),
                fill: color.withValues(alpha: glass.isDark ? 0.16 : 0.12),
                edge: color.withValues(alpha: glass.isDark ? 0.36 : 0.32)
            ),
            trailingIcon: tappable ? Icons.keyboard_arrow_down_rounded : nil,
            compact: true,
            loading: loading
        )
        .readGlobalFrame($frame)
    }
}

private enum StatusMenu {
    static func show(anchor: CGRect, columns: [BoardColumnModel], activeId: Int?, isDark: Bool) async -> Int? {
        let result = await Presenter.showFullScreen(transition: .opacity, duration: 0.15) {
            StatusMenuOverlay(anchor: anchor, columns: columns, activeId: activeId, isDark: isDark)
        }
        return result as? Int
    }
}

private struct StatusMenuOverlay: View {
    @Environment(\.modal) private var modal
    @Environment(\.screenPadding) private var screenPadding
    let anchor: CGRect
    let columns: [BoardColumnModel]
    let activeId: Int?
    let isDark: Bool

    @State private var menuSize: CGSize = .zero
    @State private var startDate = Date()
    @State private var finished = false

    private static let duration: Double = 0.3

    var body: some View {
        GeometryReader { proxy in
            let screen = proxy.frame(in: .global)
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { modal?.pop() }
                TimelineView(.animation(minimumInterval: nil, paused: finished)) { context in
                    let elapsed = context.date.timeIntervalSince(startDate)
                    let p = finished ? 1 : min(1, max(0, elapsed / StatusMenuOverlay.duration))
                    menu(progress: p, screen: screen)
                }
            }
        }
        .ignoresSafeArea()
        .onAppear {
            startDate = Date()
            Task {
                try? await Task.sleep(for: .milliseconds(Int(StatusMenuOverlay.duration * 1000) + 20))
                finished = true
            }
        }
    }

    private static func interval(_ t: Double, _ begin: Double, _ end: Double) -> Double {
        if t <= begin { return 0 }
        if t >= end { return 1 }
        return (t - begin) / (end - begin)
    }

    private func growsLeft(_ screen: CGRect) -> Bool {
        let left = anchor.minX - screen.minX
        let right = screen.width - (anchor.maxX - screen.minX)
        return left > right
    }

    private func menu(progress p: Double, screen: CGRect) -> some View {
        let count = columns.count
        let unit = 1.0 / (Double(count) + 1.5)
        let widthFactor = StatusMenuOverlay.interval(p, 0, unit)
        let heightFactor = StatusMenuOverlay.interval(p, 0, unit * Double(count))
        let fade = StatusMenuOverlay.interval(p, 0, 1.0 / 3.0)
        let shape = RoundedRectangle(cornerRadius: 12)
        let glass = AppGlass.of(isDark ? .dark : .light)
        let menuColor = glass.menu
        let borderColor = glass.sep
        let left = growsLeft(screen)

        return StatusMenuWidthLayout {
            ForEach(Array(columns.enumerated()), id: \.offset) { i, col in
                let start = min(1, Double(i + 1) * unit)
                let end = min(1, max(0, start + 1.5 * unit))
                item(col)
                    .opacity(StatusMenuOverlay.interval(p, start, end))
            }
        }
        .padding(.vertical, 8)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { menuSize = $0 }
        .background(alignment: left ? .topTrailing : .topLeading) {
            shape
                .fill(menuColor)
                .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
                .taskElevation6()
                .frame(
                    width: menuSize.width * CGFloat(widthFactor),
                    height: menuSize.height * CGFloat(heightFactor)
                )
        }
        .opacity(fade)
        .offset(position(screen: screen, left: left))
    }

    private func item(_ col: BoardColumnModel) -> some View {
        let isActive = col.id == activeId
        let color = PriorityUtils.statusColorOf(col.slug)
        return Button {
            modal?.pop(col.id)
        } label: {
            HStack(alignment: .center, spacing: 0) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .boxShadow(isActive ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4)] : [])
                Spacer().frame(width: 10)
                Text(PriorityUtils.columnLabel(col.name))
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isActive ? .w700 : .w400,
                        color: isActive
                            ? (isDark ? Colors.white : AppColors.textPrimary)
                            : (isDark ? Colors.white70 : AppColors.textSecondary)
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isActive {
                    Icon(Icons.check_rounded, size: 16, color: color)
                }
            }
            .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: isDark ? Colors.white : AppColors.textPrimary))
            .padding(.symmetric(horizontal: 14, vertical: 4))
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(
            pressedOpacity: 0.1,
            pressedColor: isDark ? Colors.white : Colors.black
        ))
    }

    private func position(screen: CGRect, left: Bool) -> CGSize {
        let width = screen.width
        let height = screen.height
        var x = left ? (anchor.maxX - screen.minX) - menuSize.width : anchor.minX - screen.minX
        var y = anchor.minY - screen.minY
        if x < 8 + screenPadding.leading {
            x = 8 + screenPadding.leading
        } else if x + menuSize.width > width - 8 - screenPadding.trailing {
            x = width - menuSize.width - 8 - screenPadding.trailing
        }
        if y < 8 + screenPadding.top {
            y = 8 + screenPadding.top
        } else if y + menuSize.height > height - 8 - screenPadding.bottom {
            y = height - menuSize.height - 8 - screenPadding.bottom
        }
        return CGSize(width: x, height: y)
    }
}

private struct StatusMenuWidthLayout: Layout {
    private static let minWidth: CGFloat = 112
    private static let maxWidth: CGFloat = 280
    private static let stepWidth: CGFloat = 56

    private func menuWidth(_ subviews: Subviews) -> CGFloat {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let stepped = (ideal / Self.stepWidth).rounded(.up) * Self.stepWidth
        return min(max(stepped, Self.minWidth), Self.maxWidth)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = menuWidth(subviews)
        let height = subviews.reduce(CGFloat(0)) { acc, s in
            acc + s.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for s in subviews {
            let size = s.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            s.place(
                at: CGPoint(x: bounds.minX, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: size.height)
            )
            y += size.height
        }
    }
}

private struct FilesTab: View {
    let taskId: Int
    let isDark: Bool
    @Binding var scrollPosition: ScrollPosition
    @Binding var offset: CGFloat

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.safeBottom) private var safeBottom
    @State private var didInit = false

    private func confirmDelete(_ file: TaskFileModel) async {
        let isDark = self.isDark
        let confirmed = await Presenter.showDialog {
            FileDeleteDialog(isDark: isDark)
        } as? Bool
        if confirmed != true { return }

        let (ok, err) = await provider.deleteTaskFile(taskId, file.id)
        if !ok {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(err ?? L10n.filesErrorDelete).style(nil)
            })
        }
    }

    private func showAddLinkSheet() {
        let isDark = self.isDark
        let taskId = self.taskId
        Task {
            await Presenter.showModalBottomSheet(isScrollControlled: true, backgroundColor: .clear, topRadius: 20) {
                AddExternalLinkSheet(isDark: isDark, taskId: taskId)
            }
        }
    }

    private func showAddSheet() async {
        let isDark = self.isDark
        let taskId = self.taskId
        let result = await Presenter.showModalBottomSheet(isScrollControlled: true, backgroundColor: .clear, topRadius: 20) {
            AddTaskFileSheet(isDark: isDark, taskId: taskId)
        } as? String
        if result == "external_link" {
            showAddLinkSheet()
        }
    }

    private func openFile(_ file: TaskFileModel) async {
        if !file.isOpenable { return }
        if file.isExternalLink {
            if let uri = URL(string: file.externalLink!) {
                _ = await UrlHelper.launchUrl(uri)
            }
            return
        }
        let mounted = AppRouter.shared.mountedCheck()
        let localPath = await provider.downloadFile(file.fileUrl!, file.filename)
        guard mounted() else { return }
        guard let localPath else {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(L10n.filesOpenError).style(nil)
            })
            return
        }
        _ = await OpenFilex.open(localPath)
    }

    var body: some View {
        let files = provider.filesFor(taskId)
        let isLoading = provider.isLoadingFilesFor(taskId) && files.isEmpty

        Group {
            if isLoading {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                content(files: files)
            }
        }
        .onAppear {
            guard !didInit else { return }
            didInit = true
            Task { await provider.fetchTaskFiles(taskId) }
            #if DEBUG
            switch DebugLaunch.consume("AGLIFT_FILES_SHEET") {
            case "add":
                DebugLaunch.after(3.0) { Task { await showAddSheet() } }
            case "link":
                DebugLaunch.after(3.0) { showAddLinkSheet() }
            default:
                break
            }
            #endif
        }
    }

    private func content(files: [TaskFileModel]) -> some View {
        let isUploading = provider.isUploadingFilesFor(taskId)
        let locked = provider.isTaskLocked(taskId)
        let access = AccessRules(perm: perm, entity: entityProvider)
        let canViewFiles = access.canViewTaskFiles
        let canAddFiles = access.canAddTaskFiles(provider.taskFor(taskId)) && !locked
        let fileError = canViewFiles ? provider.fileErrorFor(taskId) : L10n.accessDenied
        return ZStack(alignment: .topLeading) {
            if files.isEmpty || !canViewFiles {
                GeometryReader { proxy in
                    CenteredRefreshIndicator(onRefresh: { await provider.fetchTaskFiles(taskId) }) {
                        ScrollView(.vertical) {
                            Group {
                                if let fileError {
                                    FilesErrorState(message: fileError, onRetry: canViewFiles ? {
                                        Task { await provider.fetchTaskFiles(taskId) }
                                    } : nil)
                                } else {
                                    FilesEmptyState(isDark: isDark, locked: locked)
                                }
                            }
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .padding(.bottom, safeBottom)
                        }
                    }
                }
            } else {
                CenteredRefreshIndicator(onRefresh: { await provider.fetchTaskFiles(taskId) }) {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            if locked {
                                LockedHint(label: L10n.taskLockedHint)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            ForEach(Array(files.enumerated()), id: \.offset) { i, file in
                                if i > 0 || locked {
                                    Spacer().frame(height: 8)
                                }
                                FileCard(
                                    file: file,
                                    taskId: taskId,
                                    isDark: isDark,
                                    onDelete: !locked && access.canDeleteTaskFile(file.uploadedBy?.id)
                                        ? { Task { await confirmDelete(file) } }
                                        : nil,
                                    onTap: file.isOpenable ? { await openFile(file) } : nil
                                )
                            }
                        }
                        .padding(.fromLTRB(16, isUploading ? 52 : 16, 16, safeBottom + 96))
                    }
                    .scrollPosition($scrollPosition)
                    .trackScrollOffset($offset)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if isUploading {
                HStack(alignment: .center, spacing: 0) {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 16)
                        .frame(width: 16, height: 16)
                    Spacer().frame(width: 10)
                    Text(L10n.filesUploading)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.primary)))
                }
                .padding(.symmetric(horizontal: 16, vertical: 10))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColors.primary.withValues(alpha: 0.08))
            }

            if canAddFiles {
                AddAttachmentFab(label: L10n.filesAddAttachment) {
                    Task { await showAddSheet() }
                }
                .padding(.trailing, 16)
                .padding(.bottom, safeBottom + 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct AddAttachmentFab: View {
    let label: String
    let onPressed: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        Button(action: onPressed) {
            HStack(alignment: .center, spacing: 0) {
                Icon(Icons.add_rounded, size: 20, color: Colors.white)
                Spacer().frame(width: 8)
                Text(label)
                    .style(TextStyle.labelLarge.copyWith(
                        fontSize: AppFontSize.body,
                        fontWeight: .w600,
                        color: Colors.white
                    ))
                    .lineLimit(1)
            }
            .padding(.leading, 16)
            .padding(.trailing, 20)
            .frame(height: 56)
            .background(
                shape
                    .fill(AppColors.primary)
                    .taskElevation6()
            )
            .contentShape(shape)
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: Colors.white, radius: 16))
    }
}

private struct FileDeleteDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    let isDark: Bool

    var body: some View {
        AlertDialogView(backgroundColor: AppGlass.of(colorScheme).dialog, radius: 16) {
            Text(L10n.delete)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
        } content: {
            Text(L10n.filesDeleteConfirm)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
        } actions: {
            TextButtonView(onPressed: { modal?.pop(false) }) {
                Text(L10n.cancel).style(TextStyle(color: AppGlass.of(colorScheme).ink2))
            }
            TextButtonView(onPressed: { modal?.pop(true) }) {
                Text(L10n.delete).style(TextStyle(color: AppGlass.of(colorScheme).textInk(AppColors.error)))
            }
        }
    }
}

private struct FilesEmptyState: View {
    @Environment(\.colorScheme) private var colorScheme
    let isDark: Bool
    var locked = false

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            Icon(
                Icons.attach_file_rounded,
                size: 52,
                color: isDark ? Colors.white24 : AppColors.grey400
            )
            Spacer().frame(height: 16)
            Text(L10n.filesEmpty)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w600,
                    color: isDark ? Colors.white54 : AppColors.textSecondary
                ))
            Spacer().frame(height: 6)
            if locked {
                LockedHint(label: L10n.taskLockedHint)
                    .padding(.top, 4)
            } else {
                Text(L10n.filesEmptyDesc)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.all(32))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct FilesErrorState: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String
    let onRetry: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            Icon(onRetry == nil ? Icons.lock_outline_rounded : Icons.cloud_off_rounded, size: 48, color: AppColors.textDisabled)
            Spacer().frame(height: 16)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .multilineTextAlignment(.center)
            if let onRetry {
                Spacer().frame(height: 20)
                TextButtonView(
                    padding: EdgeInsets.fromLTRB(12, 8, 16, 8),
                    onPressed: onRetry
                ) {
                    HStack(spacing: 8) {
                        Icon(Icons.refresh_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                        Text(L10n.retry)
                            .style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                    }
                }
                .frame(minHeight: 48)
            }
        }
        .padding(.all(32))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct FileCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let file: TaskFileModel
    let taskId: Int
    let isDark: Bool
    let onDelete: (() -> Void)?
    let onTap: (() async -> Void)?

    @State private var isLoading = false

    private static let extColors: [String: Color] = [
        "pdf": Color(hex: 0xFFE53935),
        "doc": Color(hex: 0xFF1565C0),
        "docx": Color(hex: 0xFF1565C0),
        "xls": Color(hex: 0xFF2E7D32),
        "xlsx": Color(hex: 0xFF2E7D32),
        "ppt": Color(hex: 0xFFE64A19),
        "pptx": Color(hex: 0xFFE64A19),
        "jpg": Color(hex: 0xFF00897B),
        "jpeg": Color(hex: 0xFF00897B),
        "png": Color(hex: 0xFF00897B),
        "gif": Color(hex: 0xFF00897B),
        "webp": Color(hex: 0xFF00897B),
        "zip": Color(hex: 0xFF6A1B9A),
        "rar": Color(hex: 0xFF6A1B9A),
        "mp4": Color(hex: 0xFFAD1457),
        "mp3": Color(hex: 0xFFAD1457),
        "txt": Color(hex: 0xFF546E7A),
    ]

    private var isPureExternalLink: Bool {
        file.isExternalLink && file.fileExtension.isEmpty
    }

    private var iconColor: Color {
        if isPureExternalLink { return AppColors.info }
        if file.isQueued { return AppColors.warning }
        if file.isFailed { return AppColors.error }
        return FileCard.extColors[file.fileExtension] ?? AppGlass.of(colorScheme).ink2
    }

    private var icon: IconData {
        if isPureExternalLink { return Icons.link_rounded }
        let ext = file.fileExtension
        if ext == "pdf" { return Icons.picture_as_pdf_rounded }
        if ["jpg", "jpeg", "png", "gif", "webp"].contains(ext) { return Icons.image_rounded }
        if ["mp4", "mov", "avi"].contains(ext) { return Icons.videocam_rounded }
        if ["mp3", "wav", "aac"].contains(ext) { return Icons.audiotrack_rounded }
        if ["zip", "rar", "7z"].contains(ext) { return Icons.folder_zip_rounded }
        if ["doc", "docx"].contains(ext) { return Icons.description_rounded }
        if ["xls", "xlsx"].contains(ext) { return Icons.table_chart_rounded }
        if ["ppt", "pptx"].contains(ext) { return Icons.slideshow_rounded }
        return Icons.insert_drive_file_rounded
    }

    private func handleTap() async {
        guard let onTap, !isLoading else { return }
        isLoading = true
        await onTap()
        isLoading = false
    }

    private var metaText: String {
        var parts: [String] = []
        if !file.displaySize.isEmpty { parts.append(file.displaySize) }
        if let uploadedBy = file.uploadedBy { parts.append(uploadedBy.name) }
        if file.createdAt != nil { parts.append(AppDateFormatter.relativeFromDateTime(file.createdAt)) }
        return parts.joined(separator: " · ")
    }

    private var titleColor: Color {
        if file.isQueued { return AppGlass.of(isDark ? .dark : .light).ink2 }
        return isDark ? Colors.white : AppColors.textPrimary
    }

    private var leadingIcon: some View {
        let iconColor = self.iconColor
        return ZStack {
            if file.isQueued {
                CircularProgressIndicator(color: iconColor, strokeWidth: 2, size: 20)
                    .frame(width: 20, height: 20)
            } else {
                Icon(icon, size: 22, color: iconColor)
            }
        }
        .frame(width: 42, height: 42)
        .background(RoundedRectangle(cornerRadius: 10).fill(iconColor.withValues(alpha: 0.12)))
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 0) {
            Text(file.displayName)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: titleColor))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if file.isSuccess {
                Spacer().frame(width: 6)
                FileBadge(
                    label: !file.fileExtension.isEmpty ? file.fileExtension.uppercased() : "LINK",
                    color: iconColor
                )
            }
            if file.isQueued {
                FileBadge(label: L10n.filesStatusQueued, color: AppColors.warning)
            }
            if file.isFailed {
                FileBadge(label: L10n.filesStatusFailed, color: AppColors.error)
            }
            if isLoading {
                CircularProgressIndicator(color: AppColors.textDisabled, strokeWidth: 1.5, size: 12)
                    .frame(width: 12, height: 12)
                    .padding(.leading, 4)
            }
        }
    }

    private var infoColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            titleRow
            Spacer().frame(height: 2)
            Text(metaText)
                .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                .lineLimit(1)
                .truncationMode(.tail)
            if let description = file.description, !description.isEmpty {
                Spacer().frame(height: 4)
                Text(description)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var deleteButton: some View {
        if let onDelete {
            Button(action: onDelete) {
                Icon(Icons.delete_outline_rounded, size: 18, color: AppGlass.of(colorScheme).accentInk(AppColors.error))
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: AppColors.error, radius: 16))
            .frame(width: 40, height: 40)
        }
    }

    private var card: some View {
        GlassSurface(
            padding: .fromLTRB(12, 12, 8, 12),
            borderRadius: .circular(12),
            outline: file.isFailed ? AppColors.error.withValues(alpha: 0.35) : nil
        ) {
            HStack(alignment: .center, spacing: 0) {
                leadingIcon
                Spacer().frame(width: 12)
                infoColumn
                deleteButton
            }
        }
    }

    var body: some View {
        if onTap == nil {
            card
        } else {
            InkWell(radius: 12, onTap: isLoading ? nil : { Task { await handleTap() } }) {
                card
            }
        }
    }
}

private struct FileBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w600, color: AppGlass.of(colorScheme).chipInk(color)))
            .padding(.symmetric(horizontal: 6, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 6).fill(color.withValues(alpha: 0.12)))
            .padding(.leading, 6)
    }
}

private struct SheetHandle: View {
    let isDark: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(isDark ? Colors.white24 : AppColors.grey200)
            .frame(width: 36, height: 4)
            .frame(maxWidth: .infinity)
    }
}

private struct AddExternalLinkSheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    let isDark: Bool
    let taskId: Int

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(\.modal) private var modal

    @State private var url = ""
    @State private var name = ""
    @State private var desc = ""
    @State private var isBusy = false
    @State private var error: String?

    private func submit() async {
        let url = self.url.trimmed
        let name = self.name.trimmed

        if url.isEmpty {
            error = L10n.filesValidationUrl
            return
        }
        if name.isEmpty {
            error = L10n.filesValidationName
            return
        }

        isBusy = true
        error = nil

        let (ok, err) = await provider.addExternalLink(
            taskId,
            url: url,
            name: name,
            description: desc.trimmed
        )

        if ok {
            modal?.pop()
        } else {
            isBusy = false
            error = err ?? L10n.filesErrorAddLink
        }
    }

    var body: some View {
        GlassSurface(
            padding: .fromLTRB(20, 16, 20, 28 + safeBottom),
            borderRadius: .vertical(top: 20),
            fill: AppGlass.of(isDark ? .dark : .light).sheet,
            blur: 30,
            elevated: false
        ) {
            VStack(alignment: .leading, spacing: 0) {
                SheetHandle(isDark: isDark)
                Spacer().frame(height: 16)
                Text(L10n.filesAddLink)
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark ? Colors.white : AppColors.textPrimary
                    ))
                Spacer().frame(height: 16)
                SheetField(
                    label: L10n.filesLinkUrl,
                    hint: L10n.filesLinkUrlHint,
                    text: $url,
                    isDark: isDark,
                    keyboardType: .url
                )
                Spacer().frame(height: 12)
                SheetField(
                    label: L10n.filesLinkName,
                    hint: L10n.filesLinkNameHint,
                    text: $name,
                    isDark: isDark,
                    capitalization: .words
                )
                Spacer().frame(height: 12)
                SheetField(
                    label: L10n.filesDescription,
                    hint: L10n.filesDescriptionHint,
                    text: $desc,
                    isDark: isDark,
                    maxLines: 2
                )
                if let error {
                    Spacer().frame(height: 8)
                    Text(error)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.error)))
                }
                Spacer().frame(height: 20)
                SheetSaveButton(isBusy: isBusy) {
                    Task { await submit() }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, viewInsetsBottom)
    }
}

private struct SheetSaveButton: View {
    let isBusy: Bool
    let onPressed: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        Button(action: onPressed) {
            ZStack {
                if isBusy {
                    CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 20)
                        .frame(width: 20, height: 20)
                } else {
                    Text(L10n.save)
                        .style(TextStyle.elevatedButton.copyWith(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: Colors.white
                        ))
                }
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                shape
                    .fill(isBusy ? AppColors.primary.withValues(alpha: 0.5) : AppColors.primary)
                    .shadow(color: isBusy ? .clear : Color.black.opacity(0.12), radius: 1, y: 1)
            )
            .contentShape(shape)
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: Colors.white, radius: 12))
        .disabled(isBusy)
    }
}

private struct AddTaskFileSheet: View {
    let isDark: Bool
    let taskId: Int

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(\.modal) private var modal
    @Environment(\.safeBottom) private var safeBottom

    @State private var isUploading = false
    @State private var error: String?

    private var mounted: Bool { modal?.isShown ?? true }

    private func pick(_ type: FileType) async {
        let result = await FilePicker.pickFiles(type: type, allowMultiple: true)
        guard let result, !result.isEmpty, mounted else { return }

        let files = result.map { (path: $0.path, name: $0.name) }
        if files.isEmpty { return }

        isUploading = true
        error = nil

        let (success, total, err) = await provider.uploadTaskFiles(taskId, files)

        if !mounted { return }
        if let err {
            isUploading = false
            error = err
            return
        }
        modal?.pop()
        ScaffoldMessenger.shared.showSnackBar(SnackBar(behavior: .floating) {
            Text(L10n.filesUploadSuccess(success, total)).style(nil)
        })
    }

    var body: some View {
        GlassSurface(
            padding: .fromLTRB(20, 16, 20, 28 + safeBottom),
            borderRadius: .vertical(top: 20),
            fill: AppGlass.of(isDark ? .dark : .light).sheet,
            blur: 30,
            elevated: false
        ) {
            VStack(alignment: .leading, spacing: 0) {
                SheetHandle(isDark: isDark)
                Spacer().frame(height: 16)
                Text(L10n.filesAddAttachment)
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark ? Colors.white : AppColors.textPrimary
                    ))
                Spacer().frame(height: 16)
                if isUploading {
                    HStack(alignment: .center, spacing: 0) {
                        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 20)
                            .frame(width: 20, height: 20)
                        Spacer().frame(width: 12)
                        Text(L10n.filesUploading)
                            .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.symmetric(vertical: 20))
                } else {
                    PickOption(
                        icon: Icons.photo_library_rounded,
                        label: L10n.filesPickGallery,
                        desc: L10n.filesPickGalleryDesc,
                        isDark: isDark,
                        onTap: { Task { await pick(.image) } }
                    )
                    Spacer().frame(height: 8)
                    PickOption(
                        icon: Icons.folder_rounded,
                        label: L10n.filesPickFiles,
                        desc: L10n.filesPickFilesDesc,
                        isDark: isDark,
                        onTap: { Task { await pick(.any) } }
                    )
                    Spacer().frame(height: 8)
                    PickOption(
                        icon: Icons.link_rounded,
                        label: L10n.filesAddLinkExt,
                        desc: L10n.filesAddLinkExtDesc,
                        isDark: isDark,
                        onTap: { modal?.pop("external_link") }
                    )
                }
                if let error {
                    Spacer().frame(height: 8)
                    Text(error)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.error)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct PickOption: View {
    let icon: IconData
    let label: String
    let desc: String
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 12, onTap: onTap) {
            HStack(alignment: .center, spacing: 0) {
                Icon(icon, size: 20, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 10).fill(AppColors.primary.withValues(alpha: 0.1)))
                Spacer().frame(width: 14)
                VStack(alignment: .leading, spacing: 0) {
                    Text(label)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? Colors.white : AppColors.textPrimary
                        ))
                    Spacer().frame(height: 2)
                    Text(desc)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                }
                .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: isDark ? Colors.white.withValues(alpha: 0.3) : AppGlass.of(isDark ? .dark : .light).ink2
                )
            }
            .padding(.symmetric(horizontal: 16, vertical: 14))
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isDark ? Colors.white.withValues(alpha: 0.05) : AppColors.background)
            )
        }
    }
}

private struct SheetField: View {
    let label: String
    let hint: String
    @Binding var text: String
    let isDark: Bool
    var maxLines: Int = 1
    var keyboardType: TextInputType = .text
    var capitalization: TextCapitalization = .none

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).ink2))
            Spacer().frame(height: 6)
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : AppColors.background,
                    contentPadding: .symmetric(horizontal: 14, vertical: 10),
                    border: .outline(radius: 12, color: nil, width: 0)
                ),
                style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ),
                keyboardType: keyboardType,
                textCapitalization: capitalization,
                maxLines: maxLines,
                minLines: 1
            )
        }
    }
}

struct TabWarp {
    let from: Int
    let slot: Int
    let target: Int
    var launched: Bool

    func barValue(pagerValue: CGFloat) -> CGFloat {
        guard launched else { return CGFloat(from) }
        let progress = min(max((pagerValue - CGFloat(slot)) / CGFloat(target - slot), 0), 1)
        return CGFloat(from) + CGFloat(target - from) * progress
    }

    func labelDistance(_ i: Int, barValue: CGFloat) -> CGFloat {
        let progress = abs(barValue - CGFloat(target)) / CGFloat(abs(target - from))
        if i == target { return progress }
        if i == from { return 1 - progress }
        return 1
    }
}

private final class BadgeLife {
    var alive = true
    var routeId: UUID?
}
