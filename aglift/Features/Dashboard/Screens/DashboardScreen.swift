import SwiftUI
import Observation
import UIKit

struct DashboardScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom
    @Environment(\.scenePhase) private var scenePhase
    @Environment(DashboardViewModel.self) private var dashboardProvider
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(AuthViewModel.self) private var auth
    @Environment(ThemeViewModel.self) private var themeProvider
    @Environment(PermissionViewModel.self) private var permProvider
    @Environment(ApprovalViewModel.self) private var approval
    @Environment(MyTaskViewModel.self) private var taskProvider
    @Environment(FinanceRequestRegistry.self) private var financeRegistry
    @Environment(NotificationViewModel.self) private var notifications

    @State private var currentNav: NavItem = DashboardScreen.initialNav
    @State private var isAddOpen = false
    @State private var addMenu = OverlayAnimator()
    @State private var midnightTimer = MidnightScheduler()
    @State private var didInit = false
    @State private var myTaskFilter: TaskFilter?

    private static var initialNav: NavItem {
        #if DEBUG
        return DebugLaunch.initialTab
        #else
        return .home
        #endif
    }

    var body: some View {
        let isTablet = screenSize.width >= 600
        let fadeBase = AppGlass.of(colorScheme).page

        Scaffold(
            appBar: {
                CustomAppBar(title: AppStrings.appName, showBack: false, actions: {
                    NotificationBell(count: notifications.unreadCount ?? 0, onTap: { Task { await openNotifications() } })
                    Spacer().frame(width: 8)
                })
            },
            body: {
                ZStack(alignment: .bottom) {
                    Group {
                        if isTablet {
                            Group {
                                if currentNav == .home {
                                    ShrinkWrapHeight { buildBody() }
                                } else {
                                    buildBody()
                                }
                            }
                            .frame(maxWidth: 800)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            buildBody()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    LinearGradient(
                        stops: [
                            .init(color: fadeBase.withValues(alpha: 0), location: 0),
                            .init(color: fadeBase.withValues(alpha: 0.6), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 110)
                    .frame(maxWidth: .infinity)
                    .offset(y: safeBottom)
                    .allowsHitTesting(false)

                    FloatingNavBar(
                        current: currentNav,
                        onTap: onNavTap,
                        isAddOpen: isAddOpen,
                        approvalBadge: approval.pendingCount
                    )
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
        )
        .overlay { PageSnackBarHost() }
        .overlay {
            if addMenu.shown {
                QuickAddMenu(t: addMenu.value, closing: addMenu.closing, safeBottom: safeBottom, onDismiss: { dismissAddMenu() }, onItemTap: onAddItemTap)
                    .onAppear {
                        #if DEBUG
                        if let t = DebugLaunch.fanFreeze {
                            addMenu.value = t
                            return
                        }
                        #endif
                        addMenu.forward(0.9)
                    }
            }
        }
        .onAppear(perform: initOnce)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                if isNewDay() { refreshPermissions(force: true) }
                Task { await dashboardProvider.fetchDashboard() }
                Task { await notifications.refreshSummary() }
            } else if phase == .background {
                midnightTimer.schedule()
            }
        }
    }

    private func initOnce() {
        if didInit { return }
        didInit = true
        #if DEBUG
        DebugLaunch.runAction(quickAdd: { openAddMenu() }, openMyTask: { openMyTask($0) })
        #endif
        let entityVM = entityProvider
        let permVM = permProvider
        let dashboardVM = dashboardProvider
        midnightTimer.onFire = {
            DashboardScreen.refreshPermissions(entityVM, permVM, force: true)
            Task { await dashboardVM.fetchDashboard() }
        }
        midnightTimer.schedule()
        dashboardProvider.resetState()
        approval.resetState()
        Task { await dashboardProvider.fetchDashboard() }
        Task { await taskProvider.fetchTasks() }
        Task { await approval.fetchApprovals() }
        notifications.resetState()
        Task { await notifications.refreshSummary() }
        let push = PushNotificationService.shared
        push.markRoutingReady()
        Task { await push.start() }
        if entityProvider.entities.isEmpty {
            Task { await entityProvider.fetchWorkspaces() }
        }
        Task {
            await entityProvider.fetchUserDetails()
            if let prefersDark = entityProvider.userPrefersDark {
                themeProvider.applyFromApi(prefersDark)
            }
        }
    }

    private func refreshPermissions(force: Bool = false) {
        DashboardScreen.refreshPermissions(entityProvider, permProvider, force: force)
    }

    private static func refreshPermissions(_ entityVM: EntityViewModel, _ permVM: PermissionViewModel, force: Bool) {
        guard let entity = entityVM.selectedEntity, let companyId = entity.companyId else { return }
        Task {
            await permVM.fetchPermissions(userId: entity.id, companyId: companyId, force: force)
        }
    }

    private func isNewDay() -> Bool {
        guard let lastFetched = permProvider.lastFetchedAt else { return true }
        let now = DateTime.now()
        return lastFetched.day != now.day ||
            lastFetched.month != now.month ||
            lastFetched.year != now.year
    }

    private func onNavTap(_ item: NavItem) {
        if item == .add {
            if isAddOpen { closeAddMenu() } else { openAddMenu() }
            return
        }
        if isAddOpen { closeAddMenu() }
        setNav(item)
    }

    private func setNav(_ item: NavItem, taskFilter: TaskFilter? = nil) {
        if currentNav == .myTask && item != .myTask && taskProvider.filter.hasActiveFilter {
            let tasks = taskProvider
            Task { await tasks.clearFilter() }
        }
        if item == .home && currentNav != .home {
            let dashboard = dashboardProvider
            Task { await dashboard.fetchDashboard() }
            let notifications = notifications
            Task { await notifications.refreshSummary() }
        }
        currentNav = item
        myTaskFilter = taskFilter
    }

    private func openMyTask(_ due: String) {
        let summary = dashboardProvider.data?.tasks
        if summary == nil {
            setNav(.myTask)
            return
        }
        setNav(.myTask, taskFilter: TaskFilter(scope: "assigned", due: due))
    }

    private func openMyTaskWeek() {
        setNav(.myTask, taskFilter: TaskFilter(
            scope: "assigned",
            due: "upcoming",
            dueDays: DashboardViewModel.deadlineWeekDays
        ))
    }

    private func openTaskDetail(_ task: TaskModel) {
        let dashboard = dashboardProvider
        Task {
            await AppRouter.shared.pushForResult(TaskDetailScreen(taskId: task.id, initialTask: task))
            await dashboard.fetchDashboard()
        }
    }

    private func openNotifications() async {
        let notifications = notifications
        await AppRouter.shared.pushForResult(NotificationScreen())
        Task { await notifications.refreshSummary() }
    }

    private var tasksHidden: Bool {
        let data = dashboardProvider.data
        let forbidden = taskProvider.forbidden
        let perm = permProvider
        return (data?.tasksUnavailable ?? false) ||
            forbidden ||
            (perm.isInitialized && !perm.can(AppPermissions.viewTasks))
    }

    private func openAddMenu() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        isAddOpen = true
        addMenu.insert()
    }

    private func dismissAddMenu(then next: (() -> Void)? = nil) {
        guard !addMenu.closing else { return }
        addMenu.animateBack(.timingCurve(0.55, 0.055, 0.675, 0.19, duration: 0.22), duration: 0.22) {
            onAddMenuDismissed()
            next?()
        }
    }

    private func onAddItemTap(_ option: QuickAddOption) {
        dismissAddMenu {
            onQuickAdd(option.action)
        }
    }

    private func onQuickAdd(_ action: QuickAddAction) {
        switch action {
        case .task:
            openCreateTask()
        case .project:
            openCreateProject()
        case .ticket:
            openCreateTicket()
        case .advance:
            Task { await openFinanceRequestCreate(.advance) }
        case .settlement:
            Task { await openCreateSettlement() }
        case .reimbursement:
            Task { await openFinanceRequestCreate(.reimbursement) }
        case .pettyCash:
            Task { await openFinanceRequestCreate(.pettyCash) }
        }
    }

    private func openCreateSettlement() async {
        guard let created = await showSettlementAdvancePicker() else { return }
        AppRouter.shared.push(SettlementDetailScreen(settlementId: created.id))
    }

    private func openCreateTask() {
        let dashboard = dashboardProvider
        Task {
            await AppRouter.shared.pushForResult(TaskFormScreen())
            await dashboard.fetchDashboard()
        }
    }

    private func openCreateProject() {
        AppRouter.shared.push(ProjectFormScreen())
    }

    private func openCreateTicket() {
        AppRouter.shared.push(TicketFormScreen())
    }

    private func onAddMenuDismissed() {
        addMenu.remove()
        isAddOpen = false
    }

    private func closeAddMenu() {
        if isAddOpen {
            dismissAddMenu()
        }
    }

    private func showEntitySwitcher() {
        let entityVM = entityProvider
        let dashboardVM = dashboardProvider
        let permVM = permProvider
        let themeVM = themeProvider
        let taskVM = taskProvider
        let approvalVM = approval
        let financeVM = financeRegistry
        let notificationVM = notifications
        Task {
            await Presenter.showModalBottomSheet(
                isScrollControlled: true,
                backgroundColor: .clear,
                barrierColor: Colors.black.withValues(alpha: 0.45),
                topRadius: 24
            ) {
                EntitySwitcherSheet(onSelected: { entity in
                    await DashboardScreen.onEntitySwitched(entity, entityVM: entityVM, dashboardVM: dashboardVM, permVM: permVM, themeVM: themeVM, taskVM: taskVM, approvalVM: approvalVM, financeVM: financeVM, notificationVM: notificationVM)
                })
            }
        }
    }

    private static func onEntitySwitched(
        _ entity: EntityModel,
        entityVM: EntityViewModel,
        dashboardVM: DashboardViewModel,
        permVM: PermissionViewModel,
        themeVM: ThemeViewModel,
        taskVM: MyTaskViewModel,
        approvalVM: ApprovalViewModel,
        financeVM: FinanceRequestRegistry,
        notificationVM: NotificationViewModel
    ) async {
        await SwitchLoadingOverlay.show(action: {
            permVM.resetState()
            dashboardVM.resetState()
            approvalVM.resetState()
            notificationVM.resetState()
            financeVM.resetAll()

            entityVM.selectEntity(entity)
            Task { await PushNotificationService.shared.registerToken() }

            if let companyId = entity.companyId {
                Task {
                    await permVM.fetchPermissions(userId: entity.id, companyId: companyId, force: true)
                }
            }

            Task { await dashboardVM.fetchDashboard() }
            Task { await taskVM.fetchTasks() }
            Task { await approvalVM.fetchApprovals() }
            Task { await notificationVM.refreshSummary() }
            await Task { await entityVM.fetchUserDetails() }.value
            if let prefersDark = entityVM.userPrefersDark {
                themeVM.applyFromApi(prefersDark)
            }
        }, minDuration: 0.8)
    }

    @ViewBuilder
    private func buildBody() -> some View {
        switch currentNav {
        case .approval:
            ApprovalScreen()
        case .myTask:
            MyTaskScreen(initialFilter: myTaskFilter)
        case .account:
            ProfileScreen()
        default:
            CenteredRefreshIndicator(onRefresh: {
                async let dashboard: Void = dashboardProvider.fetchDashboard()
                async let tasks: Void = taskProvider.fetchTasks()
                async let approvals: Void = approval.fetchApprovals()
                async let notificationSummary: Void = notifications.refreshSummary()
                _ = await (dashboard, tasks, approvals, notificationSummary)
                await entityProvider.fetchUserDetails()
            }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        buildGreeting()
                        buildQuickAccess()
                        if !tasksHidden {
                            buildTodayTasks()
                        }
                        buildPendingApprovals()
                        if !tasksHidden {
                            buildDeadlineWeek()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 80)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func buildTodayTasks() -> some View {
        let isDark = colorScheme == .dark
        let summary = dashboardProvider.data?.tasks
        let todayTasks = summary?.todayItems ?? taskProvider.tasks.filter { $0.isDueToday && !$0.isCompleted }
        let count = summary?.todayOpen ?? todayTasks.count
        let doneToday = summary?.todayCompleted ?? taskProvider.tasks.filter { $0.isDueToday && $0.isCompleted }.count
        let failed = summary == nil && taskProvider.tasks.isEmpty && !taskProvider.isLoading && taskProvider.error != nil && !taskProvider.forbidden
        let displayTasks = Array(todayTasks.prefix(3))
        let extra = count - displayTasks.count
        let glass = AppGlass.of(colorScheme)
        let borderColor = glass.sep

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(L10n.dashboardTodayTasks)
                    .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Color.white : AppColors.textPrimary))
                Spacer().frame(width: 8)
                CountBadge(count: count, color: isDark ? AppColors.primaryLight : AppColors.primary, isDark: isDark)
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    Text(L10n.dashboardSeeAll)
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: glass.wallpaperInk(AppColors.primary)))
                    Spacer().frame(width: 4)
                    Icon(Icons.arrow_forward_rounded, size: 12, color: glass.wallpaperInk(AppColors.primary))
                }
                .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
                .background(RoundedRectangle(cornerRadius: 8).fill(AppColors.primary.withValues(alpha: 0.1)))
                .contentShape(Rectangle())
                .pressable { openMyTask("today") }
            }
            Spacer().frame(height: 10)
            Group {
                if count == 0 && summary == nil && taskProvider.isLoading && taskProvider.tasks.isEmpty {
                    TodayEmptySkeleton()
                } else if count == 0 && failed {
                    TodayEmptyState(icon: Icons.cloud_off_rounded, color: glass.ink2, title: L10n.dashboardTasksLoadFailed, subtitle: L10n.dashboardPullToRetry, isDark: isDark)
                } else if count == 0 && doneToday > 0 {
                    TodayEmptyState(icon: Icons.task_alt_rounded, color: AppColors.success, title: L10n.dashboardTodayAllDone, subtitle: L10n.dashboardTodayAllDoneHint(doneToday), isDark: isDark)
                } else if count == 0 {
                    TodayEmptyState(icon: Icons.event_available_rounded, color: AppColors.success, title: L10n.dashboardNoTodayTasks, subtitle: L10n.dashboardNoTodayTasksHint, isDark: isDark)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(displayTasks.enumerated()), id: \.offset) { i, task in
                            let priorityColor = PriorityUtils.colorOf(task.priority)
                            let priorityLabel = PriorityUtils.labelOf(task.priority)
                            let isLast = i == displayTasks.count - 1 && extra == 0
                            VStack(spacing: 0) {
                                HStack(spacing: 0) {
                                    Circle()
                                        .fill(priorityColor)
                                        .frame(width: 8, height: 8)
                                    Spacer().frame(width: 10)
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(task.heading)
                                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Color.white : AppColors.textPrimary))
                                            .lineLimit(1)
                                        if let projectName = task.projectName {
                                            Spacer().frame(height: 2)
                                            Text(projectName)
                                                .style(TextStyle(fontSize: AppFontSize.caption, color: glass.ink2))
                                                .lineLimit(1)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Spacer().frame(width: 8)
                                    Text(priorityLabel)
                                        .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: glass.chipInk(priorityColor)))
                                        .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 2))
                                        .background(RoundedRectangle(cornerRadius: 6).fill(priorityColor.withValues(alpha: 0.12)))
                                    if task.isOverdue {
                                        Spacer().frame(width: 6)
                                        Text("⚠️").style(TextStyle(fontSize: AppFontSize.small))
                                    }
                                }
                                .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
                                if !isLast {
                                    FDivider(height: 1, indent: 32, endIndent: 14, color: borderColor)
                                }
                            }
                        }
                        if extra > 0 {
                            Text(L10n.dashboardMoreItems(extra))
                                .style(TextStyle(fontSize: AppFontSize.small, color: glass.ink2, italic: true))
                                .padding(EdgeInsets.fromLTRB(14, 4, 14, 12))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .dashboardCard()
        }
        .padding(EdgeInsets.fromLTRB(16, 20, 16, 0))
    }

    @ViewBuilder
    private func buildPendingApprovals() -> some View {
        let isDark = colorScheme == .dark
        let pending = approval.pendingApprovals

        if !pending.isEmpty && approval.errorMessage == nil {
            let displayItems = Array(pending.prefix(3))
            let borderColor = AppGlass.of(colorScheme).sep

            VStack(alignment: .leading, spacing: 0) {
                DashboardSectionHeader(
                    title: L10n.dashboardPendingApprovals,
                    count: pending.count,
                    color: isDark ? AppColors.primaryLight : AppColors.primary,
                    isDark: isDark,
                    onSeeAll: { setNav(.approval) }
                )
                Spacer().frame(height: 10)
                DashboardSectionCard(isDark: isDark) {
                    VStack(spacing: 0) {
                        ForEach(Array(displayItems.enumerated()), id: \.offset) { i, item in
                            let isLast = i == displayItems.count - 1
                            let color = ApprovalModuleBadge.colorOf(item.module)
                            let openable = canOpenApprovalDocument(item)
                            let time = AppDateFormatter.relativeTime(item.requestedAt)
                            let meta = !item.requestedByName.isEmpty ? "\(item.requestedByName) · \(time)" : time
                            VStack(spacing: 0) {
                                InkWell(onTap: openable ? { openApprovalDocument(item) } : nil) {
                                    HStack(spacing: 0) {
                                        Icon(ApprovalModuleBadge.iconOf(item.module), size: 16, color: AppGlass.of(colorScheme).accentInk(color))
                                            .frame(width: 30, height: 30)
                                            .background(RoundedRectangle(cornerRadius: 8).fill(color.withValues(alpha: 0.1)))
                                        Spacer().frame(width: 10)
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(item.title)
                                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Color.white : AppColors.textPrimary))
                                                .lineLimit(1)
                                            Spacer().frame(height: 2)
                                            Text(meta)
                                                .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(colorScheme).ink2))
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        if openable {
                                            Spacer().frame(width: 8)
                                            Icon(Icons.chevron_right_rounded, size: 18, color: AppGlass.of(colorScheme).ink2)
                                        }
                                    }
                                    .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                if !isLast {
                                    FDivider(height: 1, indent: 54, endIndent: 14, color: borderColor)
                                }
                            }
                        }
                    }
                }
            }
            .padding(EdgeInsets.fromLTRB(16, 20, 16, 0))
        }
    }

    @ViewBuilder
    private func buildDeadlineWeek() -> some View {
        let dash = dashboardProvider
        if !(dash.data != nil && dash.data!.tasks == nil) {
            deadlineWeekSection(dash)
        }
    }

    private func deadlineWeekSection(_ dash: DashboardViewModel) -> some View {
        let isDark = colorScheme == .dark
        let now = DateTime.now()
        let today = DateTime(now.year, now.month, now.day)
        let overdue = dash.overdueTasks
        let week = dash.weekTasks
        let maxRows = DashboardViewModel.deadlineLimit
        let overdueShown = min(overdue.count, max(2, maxRows - week.count))
        let weekShown = min(week.count, maxRows - overdueShown)
        let rows: [(task: TaskModel, overdue: Bool)] =
            overdue.prefix(overdueShown).map { (task: $0, overdue: true) } + week.prefix(weekShown).map { (task: $0, overdue: false) }
        let count = dash.weekTotal
        let borderColor = AppGlass.of(colorScheme).sep

        let dayDiff: (String?) -> Int? = { dueDate in
            guard let dueDate, let d = DateTime.tryParse(dueDate) else { return nil }
            return DateTime(d.year, d.month, d.day).difference(today).inDays
        }

        return VStack(alignment: .leading, spacing: 0) {
            DashboardSectionHeader(
                title: L10n.dashboardDeadlineWeek,
                count: count,
                color: isDark ? Color(hex: 0xFFEF9A9A) : Color(hex: 0xFFC62828),
                background: AppColors.error,
                isDark: isDark,
                onSeeAll: { openMyTaskWeek() }
            )
            Spacer().frame(height: 10)
            DashboardSectionCard(isDark: isDark) {
                if !dash.deadlinesLoaded && dash.deadlinesFailed {
                    DashboardCompactEmpty(icon: Icons.cloud_off_rounded, color: AppGlass.of(colorScheme).ink2, text: L10n.dashboardTasksLoadFailed, isDark: isDark)
                } else if !dash.deadlinesLoaded {
                    TodayEmptySkeleton()
                } else if rows.isEmpty {
                    DashboardCompactEmpty(icon: Icons.event_available_rounded, color: AppColors.success, text: L10n.dashboardDeadlineWeekEmpty, isDark: isDark)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                            let task = row.task
                            let isOverdue = row.overdue
                            let isLast = i == rows.count - 1 && dash.overdueTotal == 0
                            let diff = dayDiff(task.dueDate)
                            let label: String = {
                                guard let diff else { return "—" }
                                if isOverdue { return L10n.daysLate(max(1, -diff)) }
                                if diff == 1 { return L10n.dueTomorrow }
                                return L10n.daysLeft(diff)
                            }()
                            let labelColor: Color = {
                                guard let diff else { return AppColors.info }
                                if isOverdue { return AppColors.error }
                                if diff == 1 { return AppColors.warning }
                                return AppColors.info
                            }()
                            let iconColor = isOverdue ? AppColors.error : AppColors.primary
                            VStack(spacing: 0) {
                                InkWell(onTap: { openTaskDetail(task) }) {
                                    HStack(spacing: 0) {
                                        Icon(isOverdue ? Icons.warning_amber_rounded : Icons.task_alt_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(iconColor))
                                            .frame(width: 30, height: 30)
                                            .background(RoundedRectangle(cornerRadius: 8).fill(iconColor.withValues(alpha: 0.1)))
                                        Spacer().frame(width: 10)
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(task.heading)
                                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Color.white : AppColors.textPrimary))
                                                .lineLimit(2)
                                            if let projectName = task.projectName {
                                                Spacer().frame(height: 2)
                                                Text(projectName)
                                                    .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(colorScheme).ink2))
                                                    .lineLimit(1)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        Spacer().frame(width: 8)
                                        Text(label)
                                            .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(labelColor)))
                                            .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 2))
                                            .background(RoundedRectangle(cornerRadius: 8).fill(labelColor.withValues(alpha: labelColor == AppColors.warning ? 0.15 : 0.12)))
                                    }
                                    .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                if !isLast {
                                    FDivider(height: 1, indent: 54, endIndent: 14, color: borderColor)
                                }
                            }
                        }
                        if dash.overdueTotal > 0 {
                            InkWell(onTap: { openMyTask("overdue") }) {
                                HStack(spacing: 0) {
                                    Icon(Icons.warning_amber_rounded, size: 14, color: AppGlass.of(colorScheme).accentInk(AppColors.error))
                                    Spacer().frame(width: 6)
                                    Text(L10n.dashboardOverdueTasks(dash.overdueTotal))
                                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(colorScheme).textInk(AppColors.error)))
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Icon(Icons.arrow_forward_rounded, size: 12, color: AppGlass.of(colorScheme).accentInk(AppColors.error))
                                }
                                .padding(EdgeInsets.fromLTRB(14, 10, 14, 12))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 20, 16, 0))
    }

    private func buildQuickAccess() -> some View {
        let isDark = colorScheme == .dark
        return VStack(alignment: .leading, spacing: 0) {
            Text(L10n.dashboardQuickAccess)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Color.white : AppColors.textPrimary))
            Spacer().frame(height: 12)
            MenuGrid(items: [
                MenuGridItem(icon: Icons.task_alt_rounded, label: L10n.myTask, color: AppColors.primary) {
                    setNav(.myTask)
                },
                MenuGridItem(icon: Icons.folder_special_rounded, label: L10n.project, color: Color(hex: 0xFF5C6BC0)) {
                    AppRouter.shared.push(ProjectScreen())
                },
                MenuGridItem(icon: Icons.confirmation_number_rounded, label: L10n.ticket, color: Color(hex: 0xFFFF7043)) {
                    AppRouter.shared.push(TicketScreen())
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
                MenuGridItem(icon: Icons.grid_view_rounded, label: L10n.more, color: Color(hex: 0xFF607D8B)) {
                    AppRouter.shared.push(MoreScreen(onSelectTab: { item in
                        AppRouter.shared.pop()
                        setNav(item)
                    }))
                },
            ])
        }
        .padding(EdgeInsets.fromLTRB(16, 20, 16, 0))
    }

    private func buildGreeting() -> some View {
        let now = DateTime.now()
        let hour = now.hour
        let greeting: String
        let greetingIcon: IconData

        if hour < 11 {
            greeting = L10n.greetingMorning
            greetingIcon = Icons.wb_sunny_outlined
        } else if hour < 15 {
            greeting = L10n.greetingAfternoon
            greetingIcon = Icons.wb_sunny_rounded
        } else if hour < 18 {
            greeting = L10n.greetingEvening
            greetingIcon = Icons.wb_twilight_rounded
        } else {
            greeting = L10n.greetingNight
            greetingIcon = Icons.nights_stay_outlined
        }

        let dateLocale = L10n.languageCode == "id" ? "id_ID" : "en_US"
        let dateStr = DateFormat("EEEE, d MMM", dateLocale).format(now)
        let userName = entityProvider.selectedEntity?.userName ?? auth.currentUser?.name ?? L10n.defaultUserName
        let entity = entityProvider.selectedEntity
        let steel = Color(hex: 0xFFB8D2EC)
        let hairline = Color(.sRGB, red: 150 / 255, green: 190 / 255, blue: 230 / 255, opacity: 0.22)
        let workspaceName = (entity?.companyName.isEmpty == false) ? entity!.companyName : (entity?.appName ?? "—")
        let canSwitch = entityProvider.entities.count > 1

        let summary = dashboardProvider.data?.tasks
        let tasksLoading = summary == nil && taskProvider.tasks.isEmpty && (taskProvider.isLoading || taskProvider.error != nil)
        let todayTasks = taskProvider.tasks.filter { $0.isDueToday }
        let todayTotal = summary.map { $0.todayOpen + $0.todayCompleted } ?? todayTasks.count
        let todayDone = summary?.todayCompleted ?? todayTasks.filter { $0.isCompleted }.count
        let deadlineCount = dashboardProvider.weekTotal
        let pending = approval.pendingCount
        let approvalLoading = pending == 0 && (approval.isLoading || approval.errorMessage != nil)
        let unreadNotifications = notifications.unreadCount
        let tasksHidden = self.tasksHidden

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Icon(greetingIcon, size: 16, color: Colors.white70)
                        Spacer().frame(width: 6)
                        Text("\(greeting) · \(dateStr)")
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w400, color: Color.white.withValues(alpha: 0.8)))
                            .lineLimit(1)
                    }
                    Spacer().frame(height: 4)
                    Text(userName)
                        .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w700, color: Colors.white, height: 1.2))
                    if let department = entity?.department {
                        Spacer().frame(height: 4)
                        HStack(spacing: 0) {
                            Icon(Icons.work_outline_rounded, size: 12, color: steel)
                            Spacer().frame(width: 4)
                            Text(department)
                                .style(TextStyle(fontSize: AppFontSize.body, color: steel))
                                .lineLimit(1)
                        }
                    }
                    if entity != nil {
                        Spacer().frame(height: 4)
                        HStack(spacing: 0) {
                            Icon(Icons.business_rounded, size: 12, color: steel)
                            Spacer().frame(width: 4)
                            Text(workspaceName)
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: Colors.white))
                                .lineLimit(1)
                            if canSwitch {
                                Spacer().frame(width: 4)
                                Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.white)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .pressable(enabled: canSwitch) { showEntitySwitcher() }
                        .accessibilityElement(children: .combine)
                        .accessibilityAction {
                            if canSwitch { showEntitySwitcher() }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !tasksHidden {
                    Spacer().frame(width: 12)
                    TodayProgressRing(done: todayDone, total: todayTotal, loading: tasksLoading)
                }
            }
            Spacer().frame(height: 14)
            Rectangle()
                .fill(hairline)
                .frame(height: 1)
            Spacer().frame(height: 12)
            HStack(spacing: 0) {
                GreetingStat(value: approvalLoading ? "—" : String(pending), label: L10n.approvalTitle, onTap: { setNav(.approval) })
                Rectangle().fill(hairline).frame(width: 1)
                if tasksHidden {
                    GreetingStat(
                        value: unreadNotifications == nil
                            ? "—"
                            : String(unreadNotifications!),
                        label: L10n.dashboardNotifications,
                        onTap: { Task { await openNotifications() } }
                    )
                } else {
                    GreetingStat(value: dashboardProvider.deadlinesLoaded ? String(dashboardProvider.overdueTotal) : "—", label: L10n.sectionOverdue, onTap: { openMyTask("overdue") })
                    Rectangle().fill(hairline).frame(width: 1)
                    GreetingStat(value: dashboardProvider.deadlinesLoaded ? String(deadlineCount) : "—", label: L10n.dashboardStatDeadlines, onTap: { openMyTaskWeek() })
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(RadialGradient(
                    colors: [Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.45), Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: 110
                ))
                .frame(width: 220, height: 220)
                .offset(x: 60, y: -70)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0xFF0A3463), location: 0),
                        .init(color: Color(hex: 0xFF00284F), location: 0.6),
                        .init(color: Color(hex: 0xFF001A36), location: 1),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .boxShadow([
                    BoxShadow(color: Color(hex: 0xFF00284F).withValues(alpha: 0.35), blurRadius: 20, offset: .offset(0, 8)),
                ])
        )
        .padding(EdgeInsets.fromLTRB(16, 16, 16, 0))
    }
}

private extension View {
    func dashboardCard() -> some View {
        GlassSurface { self }
    }
}

@Observable
private final class OverlayAnimator {
    var shown = false
    var closing = false
    var value: Double = 0
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var forwardStart: Date?
    @ObservationIgnored private var forwardFrom: Double = 0
    @ObservationIgnored private var forwardDuration: Double = 0

    func insert() {
        generation += 1
        closing = false
        forwardStart = nil
        value = 0
        shown = true
    }

    func forward(_ duration: Double) {
        forwardStart = Date()
        forwardFrom = value
        forwardDuration = duration
        withAnimation(.linear(duration: duration)) {
            value = 1
        }
    }

    func animateBack(_ animation: Animation, duration: Double, completion: @escaping () -> Void) {
        generation += 1
        let token = generation
        closing = true
        if let start = forwardStart {
            forwardStart = nil
            let elapsed = Date().timeIntervalSince(start)
            if elapsed < forwardDuration {
                var snap = Transaction()
                snap.disablesAnimations = true
                withTransaction(snap) {
                    value = forwardFrom + (1 - forwardFrom) * elapsed / forwardDuration
                }
            }
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.generation == token else { return }
            withAnimation(animation) {
                self.value = 0
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self, self.generation == token else { return }
            completion()
        }
    }

    func remove() {
        shown = false
        closing = false
        value = 0
    }
}

private final class MidnightScheduler {
    var onFire: (() -> Void)?
    private var task: Task<Void, Never>?

    func schedule() {
        task?.cancel()
        let now = DateTime.now()
        let midnight = DateTime(now.year, now.month, now.day + 1, 0, 1)
        let delay = midnight.difference(now)
        task = Task { [weak self] in
            try? await Task.sleep(for: .microseconds(delay.inMicroseconds))
            if Task.isCancelled { return }
            self?.onFire?()
            self?.schedule()
        }
    }

    deinit {
        task?.cancel()
    }
}

private struct CountBadge: View {
    let count: Int
    let color: Color
    var background: Color? = nil
    let isDark: Bool

    var body: some View {
        Text("\(count)")
            .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: color))
            .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 6).fill((background ?? color).withValues(alpha: isDark ? 0.22 : 0.12)))
    }
}

private struct TodayEmptyState: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let color: Color
    let title: String
    let subtitle: String
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Icon(icon, size: 19, color: color)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(color.withValues(alpha: isDark ? 0.2 : 0.12)))
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white : AppColors.textPrimary))
                Spacer().frame(height: 2)
                Text(subtitle)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2, height: 1.35))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
    }
}

private struct TodayEmptySkeleton: View {
    var body: some View {
        SkeletonShimmer {
            HStack(spacing: 0) {
                SkeletonBone(height: 36, width: 36, radius: 10)
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    SkeletonBone(height: 12, width: 160)
                    Spacer().frame(height: 8)
                    SkeletonBone(height: 10, width: 220)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
    }
}

private struct NotificationBell: View {
    @Environment(\.colorScheme) private var colorScheme
    let count: Int
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let accent = isDark ? AppColors.primaryLight : AppColors.primary

        Icon(Icons.notifications_rounded, size: 20, color: accent)
            .frame(width: 36, height: 36)
            .background(Circle().fill(accent.withValues(alpha: isDark ? 0.14 : 0.08)))
            .overlay(alignment: .topTrailing) {
                if count > 0 {
                    Text(count > 99 ? "99+" : "\(count)")
                        .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: Colors.white, height: 1))
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .frame(minWidth: 18, minHeight: 18, maxHeight: 18)
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 9).fill(AppColors.error)
                                RoundedRectangle(cornerRadius: 9).strokeBorder(isDark ? AppColors.darkSurface : Colors.white, lineWidth: 2)
                            }
                        )
                        .offset(x: 4, y: -3)
                }
            }
            .padding(EdgeInsets.fromLTRB(4, 10, 4, 10))
            .contentShape(Rectangle())
            .pressable(action: onTap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(L10n.dashboardNotifications): \(count)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap() }
    }
}

private struct DashboardSectionHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let count: Int
    let color: Color
    var background: Color? = nil
    let isDark: Bool
    let onSeeAll: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text(title)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Color.white : AppColors.textPrimary))
                .lineLimit(1)
            if count > 0 {
                Spacer().frame(width: 8)
                CountBadge(count: count, color: color, background: background, isDark: isDark)
            }
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                Text(L10n.dashboardSeeAll)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(colorScheme).wallpaperInk(AppColors.primary)))
                Spacer().frame(width: 4)
                Icon(Icons.arrow_forward_rounded, size: 12, color: AppGlass.of(colorScheme).wallpaperInk(AppColors.primary))
            }
            .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
            .background(RoundedRectangle(cornerRadius: 8).fill(AppColors.primary.withValues(alpha: 0.1)))
            .fixedSize()
            .contentShape(Rectangle())
            .pressable(action: onSeeAll)
        }
    }
}

private struct DashboardSectionCard<Content: View>: View {
    let isDark: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity)
        .dashboardCard()
    }
}

private struct DashboardCompactEmpty: View {
    let icon: IconData
    let color: Color
    let text: String
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Icon(icon, size: 16, color: color)
            Spacer().frame(width: 8)
            Text(text)
                .style(TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white70 : AppColors.textSecondary))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 14))
        .frame(maxWidth: .infinity)
    }
}

private struct GreetingStat: View {
    let value: String
    let label: String
    var onTap: (() -> Void)? = nil

    var body: some View {
        let content = VStack(spacing: 0) {
            Text(value)
                .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w800, color: Colors.white, height: 1))
                .lineLimit(1)
            Spacer().frame(height: 4)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, color: Color(hex: 0xFFB8D2EC)))
                .lineLimit(1)
        }
        .padding(EdgeInsets.symmetric(horizontal: 4, vertical: 2))
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())

        if let onTap {
            content
                .pressable(action: onTap)
                .accessibilityElement(children: .combine)
                .accessibilityAction { onTap() }
        } else {
            content
        }
    }
}

private struct TodayProgressRing: View {
    let done: Int
    let total: Int
    let loading: Bool

    private var lit: Int {
        if loading || total == 0 { return 0 }
        var lit = Int((12.0 * Double(done) / Double(total)).rounded())
        if done > 0 && lit == 0 { lit = 1 }
        if done < total && lit == 12 { lit = 11 }
        return lit
    }

    var body: some View {
        let value = loading ? "—" : (total == 0 ? "0" : "\(done)/\(total)")
        let caption = total == 0 ? L10n.dashboardRingToday : L10n.dashboardRingDone

        VStack(spacing: 0) {
            Text(value)
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: Colors.white, height: 1))
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .frame(maxWidth: 58)
            Spacer().frame(height: 2)
            Text(caption.uppercased())
                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w600, color: Color(hex: 0xFFB8D2EC), letterSpacing: 0.4, height: 1.2))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(width: 54)
        }
        .frame(width: 84, height: 84)
        .background(ProgressRingSegments(lit: lit))
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption.replacingOccurrences(of: "\n", with: " ")): \(value)")
    }
}

private struct ProgressRingSegments: View {
    let lit: Int

    private static func litColor(_ t: Double) -> Color {
        Color(
            .sRGB,
            red: (125 + (201 - 125) * t) / 255,
            green: (155 + (220 - 155) * t) / 255,
            blue: (187 + (238 - 187) * t) / 255,
            opacity: 1
        )
    }

    var body: some View {
        Canvas { ctx, size in
            let scale = size.width / 128
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            for k in 0..<12 {
                var arc = Path()
                arc.addArc(center: center, radius: 54.5 * scale, startAngle: .degrees(-87 + Double(k) * 30), endAngle: .degrees(-87 + Double(k) * 30 + 24), clockwise: false)
                let color = k < lit
                    ? Self.litColor(lit == 1 ? 1 : Double(k) / Double(lit - 1))
                    : Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.18)
                ctx.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 6 * scale, lineCap: .butt))
            }
        }
        .allowsHitTesting(false)
    }
}

private struct EntitySwitcherSheet: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding
    @Environment(EntityViewModel.self) private var provider
    let onSelected: (EntityModel) async -> Void

    var body: some View {
        let bottomPadding = screenPadding.bottom
        let glass = AppGlass.of(colorScheme)

        GlassSurface(borderRadius: .vertical(top: 24), fill: glass.sheet, blur: 30, elevated: false) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(glass.ink2.withValues(alpha: 0.35))
                    .frame(width: 40, height: 4)
                    .padding(.top, 12)
                HStack(spacing: 0) {
                    Text(L10n.switchWorkspace)
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: glass.ink))
                    Spacer(minLength: 0)
                    IconButtonView(icon: Icons.close_rounded, size: 20, color: glass.ink2, padding: 0, onPressed: {
                        modal?.pop()
                    })
                }
                .padding(EdgeInsets.fromLTRB(24, 20, 24, 4))
                FDivider(height: 1)
                Group {
                    if provider.isLoading {
                        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5)
                            .padding(32)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if provider.entities.isEmpty {
                        Text(L10n.noEntitiesAvailable)
                            .style(TextStyle(color: glass.ink2))
                            .padding(32)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(provider.entities.enumerated()), id: \.offset) { i, entity in
                                    if i > 0 {
                                        FDivider(height: 1, indent: 72)
                                    }
                                    let isActive = provider.selectedEntity?.id == entity.id
                                    EntityTile(
                                        entity: entity,
                                        isActive: isActive,
                                        onTap: isActive ? nil : {
                                            modal?.pop()
                                            Task { await onSelected(entity) }
                                        }
                                    )
                                }
                            }
                            .padding(.top, 12)
                            .padding(.bottom, bottomPadding + 12)
                        }
                        .scrollIndicators(.hidden)
                        .frame(maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity)
            .frame(height: screenSize.height * 0.6, alignment: .top)
        }
    }
}

private struct EntityTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let entity: EntityModel
    let isActive: Bool
    let onTap: (() -> Void)?

    var body: some View {
        InkWell(onTap: onTap) {
            HStack(spacing: 0) {
                Icon(Icons.business_rounded, size: 22, color: isActive ? Colors.white : AppGlass.of(colorScheme).accentInk(AppColors.primary))
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isActive ? AppColors.primary : AppColors.primary.withValues(alpha: 0.1))
                    )
                Spacer().frame(width: 16)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entity.companyName)
                        .style(TextStyle.bodyLarge.copyWith(fontSize: AppFontSize.title, fontWeight: .w600, color: isActive ? AppGlass.of(colorScheme).textInk(AppColors.primary) : AppGlass.of(colorScheme).ink))
                    Spacer().frame(height: 1.26)
                    Text(entity.appName)
                        .style(TextStyle.bodyMedium.copyWith(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isActive {
                    Spacer().frame(width: 16)
                    Icon(Icons.check_circle_rounded, size: 20, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                }
            }
            .frame(minHeight: 72)
            .padding(EdgeInsets.symmetric(horizontal: 24, vertical: 4))
            .frame(maxWidth: .infinity)
        }
    }
}

private enum QuickAddAction {
    case project, task, ticket, advance, settlement, reimbursement, pettyCash
}

private struct QuickAddOption {
    let icon: IconData
    let label: String
    let description: String
    let gradientColors: [Color]
    let action: QuickAddAction
}

private struct QuickAddMenu: View, Animatable {
    var t: Double
    let closing: Bool
    let safeBottom: CGFloat
    let onDismiss: () -> Void
    let onItemTap: (QuickAddOption) -> Void

    @State private var spin = DialSpin()

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    static var items: [QuickAddOption] {
        [
            QuickAddOption(
                icon: Icons.folder_rounded,
                label: L10n.project,
                description: L10n.dashboardQuickAddProjectDesc,
                gradientColors: [Color(hex: 0xFF1D82F5), Color(hex: 0xFF0A3463)],
                action: .project
            ),
            QuickAddOption(
                icon: Icons.task_alt_rounded,
                label: L10n.dashboardTask,
                description: L10n.dashboardQuickAddTaskDesc,
                gradientColors: [Color(hex: 0xFF26C6DA), Color(hex: 0xFF00838F)],
                action: .task
            ),
            QuickAddOption(
                icon: Icons.confirmation_number_rounded,
                label: L10n.ticket,
                description: L10n.dashboardQuickAddTicketDesc,
                gradientColors: [Color(hex: 0xFFFF7043), Color(hex: 0xFFBF360C)],
                action: .ticket
            ),
        ]
    }

    static var financeItems: [QuickAddOption] {
        [
            QuickAddOption(
                icon: Icons.payments_rounded,
                label: L10n.financeAdvance,
                description: L10n.financeAdvance,
                gradientColors: [Color(hex: 0xFFFFA726), Color(hex: 0xFFE65100)],
                action: .advance
            ),
            QuickAddOption(
                icon: Icons.fact_check_rounded,
                label: L10n.financeSettlement,
                description: L10n.financeSettlement,
                gradientColors: [Color(hex: 0xFF29B6F6), Color(hex: 0xFF01579B)],
                action: .settlement
            ),
            QuickAddOption(
                icon: Icons.receipt_long_rounded,
                label: L10n.financeReimburseShort,
                description: L10n.financeReimbursement,
                gradientColors: [Color(hex: 0xFFEC407A), Color(hex: 0xFF880E4F)],
                action: .reimbursement
            ),
            QuickAddOption(
                icon: Icons.savings_rounded,
                label: L10n.financePettyCash,
                description: L10n.financePettyCash,
                gradientColors: [Color(hex: 0xFF66BB6A), Color(hex: 0xFF1B5E20)],
                action: .pettyCash
            ),
        ]
    }

    private static let fanCircle: CGFloat = 46
    private static let fanItemWidth: CGFloat = 80
    private static let fanItemHeight: CGFloat = 72

    var body: some View {
        GeometryReader { geo in
            let navBarH = 68.0 + 4.0 + safeBottom
            let cx = geo.size.width / 2
            let cy = geo.size.height - navBarH + 34
            let radius = min(160.0, geo.size.width / 2 - 44)
            let discR = radius + 52
            let options = Self.items + Self.financeItems
            let discScale = MaterialCurves.interval(0.0, 0.45, t) { MaterialCurves.cubic(0.2, 0.85, 0.25, 1.0, $0) }
            let spinIn = closing ? 0 : 70 * (1 - MaterialCurves.easeOutCubic(t))
            let theta = spin.theta + spinIn
            let count = options.count
            let active = ((Int((theta / DialSpin.step).rounded()) % count) + count) % count
            let activeOption = options[active]
            let center = CGPoint(x: cx, y: cy)

            ZStack(alignment: .topLeading) {
                Colors.black
                    .withValues(alpha: 0.45 * MaterialCurves.interval(0.0, 0.3, t, MaterialCurves.easeOut))
                    .contentShape(Rectangle())
                    .onTapGesture { onDismiss() }
                DialDisc(
                    theta: theta,
                    step: DialSpin.step,
                    trackRadius: radius,
                    tickRadius: discR - 22,
                    reveal: MaterialCurves.interval(0.2, 0.6, t)
                )
                .frame(width: discR * 2, height: discR * 2)
                .scaleEffect(max(discScale, 0.0001))
                .position(x: cx, y: cy)
                .allowsHitTesting(false)
                ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                    let angle = 90 - Self.slotOffset(i, theta, count) * DialSpin.step
                    let offTop = abs(DialSpin.wrap(angle - 90))
                    let emphasis = 1 + 0.22 * min(max(1 - offTop / (DialSpin.step * 0.65), 0), 1)
                    dialItem(option, i, cx: cx, cy: cy, radius: radius, angleDeg: angle, emphasis: emphasis)
                        .zIndex(emphasis)
                }
                VStack(spacing: 2) {
                    Text(activeOption.label)
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: Colors.white))
                        .shadow(color: Colors.black54, radius: flutterShadowRadius(10), x: 0, y: 2)
                    if activeOption.description != activeOption.label {
                        Text(activeOption.description)
                            .style(TextStyle(fontSize: AppFontSize.small, color: Colors.white.withValues(alpha: 0.85)))
                            .shadow(color: Colors.black54, radius: flutterShadowRadius(8), x: 0, y: 1)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 6))
                // Garis tepi 1pt ikut menambah ukuran, seperti Border.all di Flutter.
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        // Hampir pekat: pada 0.85 label Akses Cepat di belakangnya ikut terbaca.
                        .fill(Color(hex: 0xFF001A36).withValues(alpha: 0.96))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Colors.white.withValues(alpha: 0.08), lineWidth: 1))
                )
                // Flutter: Positioned(top: cy - discR - 58), tinggi mengikuti isi. Bingkai 120pt rata atas
                // membuat tepi ATAS gelembung yang dipatok (pusat bingkai = top + 60).
                .frame(width: 240, height: 120, alignment: .top)
                .opacity(MaterialCurves.interval(0.55, 0.85, t))
                .position(x: cx, y: cy - discR + 2)
                .allowsHitTesting(false)
                .zIndex(3)
                FanCloseButton()
                    .opacity(MaterialCurves.interval(0.0, 0.15, t))
                    .contentShape(Circle())
                    .onTapGesture { onDismiss() }
                    .position(x: cx, y: cy)
                    .zIndex(3)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        guard t >= 1, !closing else { return }
                        spin.drag(to: value.location, center: center)
                    }
                    .onEnded { _ in
                        spin.endDrag()
                    }
            )
            .dynamicTypeSize(.large)
            .accessibilityAddTraits(.isModal)
        }
        .ignoresSafeArea()
        .onDisappear { spin.stop() }
        .onChange(of: closing) { _, isClosing in
            if isClosing { spin.stop() }
        }
    }

    private static func slotOffset(_ i: Int, _ theta: Double, _ count: Int) -> Double {
        let n = Double(count)
        var d = (Double(i) - theta / DialSpin.step).truncatingRemainder(dividingBy: n)
        if d < 0 { d += n }
        if d >= n / 2 { d -= n }
        return d
    }

    private func dialItem(_ option: QuickAddOption, _ i: Int, cx: CGFloat, cy: CGFloat, radius: CGFloat, angleDeg: Double, emphasis: Double) -> some View {
        let delay = 0.11 + Double(i) * 0.05
        let p = MaterialCurves.interval(delay, delay + 0.55, t) { MaterialCurves.cubic(0.34, 1.45, 0.6, 1.0, $0) }
        let fade = MaterialCurves.interval(delay, delay + 0.2, t, MaterialCurves.easeOut)
        let angle = angleDeg * Double.pi / 180
        let visible = min(max((sin(angle) + 0.1) / 0.32, 0), 1)
        let anchor = UnitPoint(x: 0.5, y: Self.fanCircle / 2 / Self.fanItemHeight)
        return FanAction(option: option, size: Self.fanCircle, width: Self.fanItemWidth, height: Self.fanItemHeight, anchor: anchor, onTap: { onItemTap(option) })
            .scaleEffect(max((0.2 + 0.8 * p) * emphasis, 0.0001), anchor: anchor)
            .opacity(fade * visible)
            .allowsHitTesting(visible >= 0.35)
            .position(
                x: cx + radius * cos(angle) * p,
                y: cy - radius * sin(angle) * p - Self.fanCircle / 2 + Self.fanItemHeight / 2
            )
    }
}

@Observable
private final class DialSpin {
    static let step: Double = 36

    var theta: Double = DialSpin.step

    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var frame: ((CFTimeInterval) -> Bool)?
    @ObservationIgnored private var lastSlot = 1
    @ObservationIgnored private var dragAngle: Double?
    @ObservationIgnored private var samples: [(time: CFTimeInterval, theta: Double)] = []

    static func wrap(_ degrees: Double) -> Double {
        var v = degrees.truncatingRemainder(dividingBy: 360)
        if v > 180 { v -= 360 }
        if v < -180 { v += 360 }
        return v
    }

    func drag(to location: CGPoint, center: CGPoint) {
        let angle = atan2(center.y - location.y, location.x - center.x) * 180 / Double.pi
        guard let previous = dragAngle else {
            stop()
            dragAngle = angle
            samples = [(CACurrentMediaTime(), theta)]
            return
        }
        dragAngle = angle
        set(theta + Self.wrap(angle - previous))
        let now = CACurrentMediaTime()
        samples.append((now, theta))
        while samples.count > 2, now - samples[0].time > 0.09 {
            samples.removeFirst()
        }
    }

    func endDrag() {
        guard dragAngle != nil else { return }
        dragAngle = nil
        guard let first = samples.first, let last = samples.last else { snap(); return }
        let dt = last.time - first.time
        let velocity = dt > 0 ? min(max((last.theta - first.theta) / dt, -1600), 1600) : 0
        if abs(velocity) < 120 {
            snap()
        } else {
            coast(velocity)
        }
    }

    func stop() {
        link?.invalidate()
        link = nil
        frame = nil
    }

    private func set(_ value: Double) {
        theta = value
        let slot = Int((value / Self.step).rounded())
        if slot != lastSlot {
            lastSlot = slot
            HapticFeedback.selectionClick()
        }
    }

    private func snap() {
        let from = theta
        let target = (theta / Self.step).rounded() * Self.step
        let start = CACurrentMediaTime()
        run { [weak self] now in
            guard let self else { return false }
            let k = min(max((now - start) / 0.32, 0), 1)
            self.set(from + (target - from) * MaterialCurves.easeOutCubic(k))
            return k < 1
        }
    }

    private func coast(_ velocity: Double) {
        let drag = 0.0107
        let from = theta
        let start = CACurrentMediaTime()
        run { [weak self] now in
            guard let self else { return false }
            let elapsed = max(now - start, 0)
            self.set(from + velocity * (pow(drag, elapsed) - 1) / log(drag))
            if abs(velocity * pow(drag, elapsed)) > 40 { return true }
            self.snap()
            return true
        }
    }

    private func run(_ onFrame: @escaping (CFTimeInterval) -> Bool) {
        frame = onFrame
        if link == nil {
            let proxy = DisplayLinkProxy { [weak self] timestamp in
                guard let self, let frame = self.frame else { return }
                if !frame(timestamp), self.frame != nil {
                    self.stop()
                }
            }
            let displayLink = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
            displayLink.add(to: .main, forMode: .common)
            link = displayLink
        }
    }
}

private final class DisplayLinkProxy: NSObject {
    private let onFrame: (CFTimeInterval) -> Void

    init(_ onFrame: @escaping (CFTimeInterval) -> Void) {
        self.onFrame = onFrame
    }

    @objc func tick(_ link: CADisplayLink) {
        onFrame(link.targetTimestamp)
    }
}

private struct DialDisc: View {
    let theta: Double
    let step: Double
    let trackRadius: CGFloat
    let tickRadius: CGFloat
    let reveal: Double

    var body: some View {
        Circle()
            .fill(LinearGradient(
                stops: [
                    .init(color: Color(hex: 0xFF0A3463), location: 0),
                    .init(color: Color(hex: 0xFF00284F), location: 0.55),
                    .init(color: Color(hex: 0xFF001A36), location: 1),
                ],
                startPoint: UnitPoint(x: 0.325, y: 0),
                endPoint: UnitPoint(x: 0.675, y: 1)
            ))
            .shadowLayers(Circle(), [
                BoxShadow(color: Color(.sRGB, red: 0, green: 20 / 255, blue: 50 / 255, opacity: 0.8), blurRadius: 40, spreadRadius: -14, offset: .offset(0, -12)),
            ])
            .overlay {
                GeometryReader { geo in
                    Circle().fill(RadialGradient(
                        colors: [
                            Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.45),
                            Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0),
                        ],
                        center: UnitPoint(x: 0.7, y: 0.18),
                        startRadius: 0,
                        endRadius: 0.35 * min(geo.size.width, geo.size.height)
                    ))
                }
            }
            .overlay {
                Canvas { ctx, size in
                    guard reveal > 0 else { return }
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let track = Path(ellipseIn: CGRect(x: center.x - trackRadius, y: center.y - trackRadius, width: trackRadius * 2, height: trackRadius * 2))
                    ctx.stroke(track, with: .color(Color(.sRGB, red: 150 / 255, green: 190 / 255, blue: 230 / 255, opacity: 0.22 * reveal)), lineWidth: 1)

                    let minor = step / 4
                    let count = Int((360 / minor).rounded())
                    for k in 0..<count {
                        let major = k % 4 == 0
                        let a = (90 + Double(k) * minor + theta) * Double.pi / 180
                        let dir = CGPoint(x: cos(a), y: -sin(a))
                        let half: CGFloat = major ? 7 : 5
                        var tick = Path()
                        tick.move(to: CGPoint(x: center.x + dir.x * (tickRadius - half), y: center.y + dir.y * (tickRadius - half)))
                        tick.addLine(to: CGPoint(x: center.x + dir.x * (tickRadius + half), y: center.y + dir.y * (tickRadius + half)))
                        let color = major
                            ? Color(.sRGB, red: 201 / 255, green: 220 / 255, blue: 238 / 255, opacity: 0.85 * reveal)
                            : Color(.sRGB, red: 176 / 255, green: 199 / 255, blue: 221 / 255, opacity: 0.35 * reveal)
                        ctx.stroke(tick, with: .color(color), style: StrokeStyle(lineWidth: major ? 3 : 2, lineCap: .round))
                    }

                    let tipY = center.y - size.height / 2 + 19
                    var pointer = Path()
                    pointer.move(to: CGPoint(x: center.x - 7, y: tipY - 9))
                    pointer.addLine(to: CGPoint(x: center.x + 7, y: tipY - 9))
                    pointer.addLine(to: CGPoint(x: center.x, y: tipY))
                    pointer.closeSubpath()
                    ctx.fill(pointer, with: .color(Color(.sRGB, red: 201 / 255, green: 220 / 255, blue: 238 / 255, opacity: reveal)))
                }
            }
    }
}

private struct FanAction: View {
    let option: QuickAddOption
    let size: CGFloat
    let width: CGFloat
    let height: CGFloat
    let anchor: UnitPoint
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 0) {
                Icon(option.icon, size: 22, color: Colors.white)
                    .frame(width: size, height: size)
                    .background(
                        Circle().fill(LinearGradient(
                            colors: option.gradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                    )
                    .overlay(Circle().strokeBorder(Color.white.withValues(alpha: 0.16), lineWidth: 2))
                    .shadowLayers(Circle(), [
                        BoxShadow(color: (option.gradientColors.last ?? Colors.black).withValues(alpha: 0.5), blurRadius: 14, spreadRadius: -2, offset: .offset(0, 5)),
                        BoxShadow(color: Color.black.withValues(alpha: 0.2), blurRadius: 8, offset: .offset(0, 3)),
                    ])
                Spacer().frame(height: 6)
                Text(option.label)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: Colors.white))
                    .shadow(color: Colors.black45, radius: flutterShadowRadius(6), x: 0, y: 1)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(width: width, height: height, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(FanActionPressStyle(anchor: anchor))
    }
}

private struct FanCloseButton: View {
    var body: some View {
        Icon(Icons.add_rounded, size: 28, color: .white)
            .rotationEffect(.degrees(45))
            .frame(width: 50, height: 50)
            .background(
                Circle()
                    .fill(LinearGradient(colors: [Color(hex: 0xFFFF6B6B), Color(hex: 0xFFD32F2F)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadowLayers(Circle(), [
                        BoxShadow(color: Color(hex: 0xFFD32F2F).withValues(alpha: 0.55), blurRadius: 18, spreadRadius: -2, offset: .offset(0, 7)),
                    ])
            )
    }
}

private struct FanActionPressStyle: ButtonStyle {
    let anchor: UnitPoint

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1.0, anchor: anchor)
            .animation(.flutterEaseOut(0.1), value: configuration.isPressed)
    }
}
