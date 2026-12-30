import SwiftUI

private struct StepMeta {
    let icon: IconData
    let label: String
    var skippable: Bool = false
}

private let kSteps: [StepMeta] = [
    StepMeta(icon: Icons.edit_note_rounded, label: "basicInfo"),
    StepMeta(icon: Icons.folder_rounded, label: "project", skippable: true),
    StepMeta(icon: Icons.people_alt_rounded, label: "members", skippable: true),
]

private func resolveStepLabel(_ key: String) -> String {
    switch key {
    case "basicInfo": return L10n.taskBasicInfo
    case "project": return L10n.taskProjectStepLabel
    case "members": return L10n.taskMembers
    default: return key
    }
}

private typealias EnsureVisible = (String, CGRect) -> Void

private struct TaskFormTimeOfDay: Equatable {
    let hour: Int
    let minute: Int

    var minutes: Int { hour * 60 + minute }
    var hhmm: String { "\(String(format: "%02d", hour)):\(String(format: "%02d", minute))" }
}

private func taskFormUnfocus() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

private func taskFormParseColor(_ hex: String) -> Color {
    let clean: String
    if let r = hex.range(of: "#") {
        clean = hex.replacingCharacters(in: r, with: "")
    } else {
        clean = hex
    }
    let source = (clean.count == 6 ? "FF\(clean)" : clean).trimmingCharacters(in: .whitespaces)
    guard !source.isEmpty, let value = Int64(source, radix: 16) else { return AppColors.primary }
    return Color(hex: UInt32(truncatingIfNeeded: value & 0xFFFFFFFF))
}

struct TaskFormScreen: View {
    @Environment(MyTaskViewModel.self) private var myTask
    @Environment(ProjectViewModel.self) private var projectProvider
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.colorScheme) private var colorScheme

    @State private var step = 0
    @State private var pagePosition: CGFloat = 0
    @State private var alivePages: Set<Int> = [0]
    @State private var pageAnimating = false
    @State private var pageAnimGeneration = 0
    @State private var keyboardVisible = false
    @State private var focusedPage: Int?

    @State private var headingText = ""
    @State private var descText = ""
    @State private var priority = "medium"
    @State private var categoryId: Int?
    @State private var startDate: DateTime?
    @State private var dueDate: DateTime?
    @State private var startTime = TaskFormTimeOfDay(hour: 9, minute: 0)
    @State private var dueTime = TaskFormTimeOfDay(hour: 18, minute: 0)
    @State private var selectedLabelIds: [Int] = []

    @State private var projectId: Int?
    @State private var projectName: String?
    @State private var milestoneId: Int?
    @State private var milestoneStart: DateTime?
    @State private var milestoneEnd: DateTime?

    @State private var memberFilterText = ""
    @State private var memberQuery = ""
    @State private var selectedMembers: [TaskMemberModel] = []
    @State private var availableUsers: [TaskMemberModel] = []
    @State private var isLoadingUsers = false

    @State private var createdTaskId: Int?
    @State private var createdMemberIds: Set<Int> = []
    @State private var isBusy = false
    @State private var isFinishing = false
    @State private var errorMsg: String?
    @State private var errorBannerHeight: CGFloat = 0
    @State private var didInit = false

    private func initState() {
        if didInit { return }
        didInit = true
        Task { await myTask.fetchCategories() }
        Task { await myTask.fetchLabels() }
        Task { await projectProvider.fetchProjects() }
    }

    #if DEBUG
    private func debugFill(_ projectIdToPick: Int) {
        let now = DateTime.now()
        let project = projectProvider.projects.first { $0.id == projectIdToPick } ?? projectProvider.projects.first
        startDate = DateTime(now.year, now.month, now.day)
        dueDate = DateTime(now.year, now.month, now.day + 7)
        categoryId = myTask.categories.first?.id
        if let label = myTask.labels.first, selectedLabelIds.isEmpty { selectedLabelIds.append(label.id) }
        guard let project else { return }
        projectId = project.id
        projectName = project.projectName
        Task {
            await projectProvider.fetchMilestones(project.id)
            guard let m = projectProvider.milestones.first(where: { $0.id == 2 }) ?? projectProvider.milestones.first else { return }
            milestoneId = m.id
            milestoneStart = m.startDate
            milestoneEnd = m.endDate
        }
    }

    private func debugMembers(_ pid: Int) {
        Task {
            await projectProvider.fetchMembers(pid)
            availableUsers = projectProvider.members.map { m in
                TaskMemberModel(id: m.userId ?? m.id, name: m.name, email: m.email, avatar: m.avatar)
            }
        }
    }
    #endif

    private func goToStep(_ target: Int) {
        step = target
        errorMsg = nil
        alivePages.insert(target)
        pageAnimating = true
        pageAnimGeneration += 1
        let generation = pageAnimGeneration
        withAnimation(.easeInOutCubic(0.38), completionCriteria: .logicallyComplete) {
            pagePosition = CGFloat(target)
        } completion: {
            if generation != pageAnimGeneration { return }
            pageAnimating = false
            prunePages()
        }
    }

    private func prunePages() {
        if pageAnimating { return }
        let current = step
        let kept = alivePages.filter { $0 == current || (keyboardVisible && $0 == focusedPage) }
        if kept != alivePages { alivePages = kept }
    }

    private func goBack() {
        if step > 0 { goToStep(step - 1) }
    }

    private func nextFromHeader() async {
        errorMsg = nil
        if headingText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMsg = L10n.taskTitleRequired
            return
        }
        guard let start = startDate else {
            errorMsg = L10n.taskStartRequired
            return
        }
        guard let due = dueDate else {
            errorMsg = L10n.taskDeadlineRequired
            return
        }
        if start.year == due.year && start.month == due.month && start.day == due.day
            && dueTime.minutes <= startTime.minutes {
            errorMsg = L10n.taskDueTimeAfterStart
            return
        }

        isBusy = true
        let mounted = AppRouter.shared.mountedCheck()
        let fmt = DateFormat("yyyy-MM-dd")
        let desc = descText.trimmingCharacters(in: .whitespacesAndNewlines)
        var data: [String: Any?] = [
            "heading": headingText.trimmingCharacters(in: .whitespacesAndNewlines),
        ]
        if !desc.isEmpty { data["description"] = desc }
        data["priority"] = priority
        data["start_date"] = fmt.format(start)
        data["start_time"] = startTime.hhmm
        data["due_date"] = fmt.format(due)
        data["due_time"] = dueTime.hhmm
        if let categoryId { data["task_category_id"] = categoryId }

        if let createdTaskId {
            var updateData = data
            updateData["description"] = desc
            updateData.updateValue(categoryId, forKey: "task_category_id")
            let (ok, errMsg) = await myTask.updateTask(createdTaskId, updateData)
            guard mounted() else { return }
            if !ok {
                isBusy = false
                errorMsg = errMsg ?? L10n.taskUpdateFailed
                return
            }
            let labelsOk = await myTask.syncTaskLabels(createdTaskId, selectedLabelIds)
            guard mounted() else { return }
            if !labelsOk {
                isBusy = false
                errorMsg = myTask.actionError ?? L10n.editTaskSaveFailed
                return
            }
            isBusy = false
            goToStep(1)
            return
        }

        let entity = entityProvider.selectedEntity
        var createData = data
        if let entity { createData["user_ids"] = [entity.id] }
        let (ok, created, errMsg) = await myTask.createTask(createData)
        guard mounted() else { return }
        guard ok, let created else {
            isBusy = false
            errorMsg = errMsg ?? L10n.taskCreateFailed
            return
        }

        let taskId = created.id
        createdTaskId = taskId
        createdMemberIds = Set(created.members.map { $0.id })
        if !selectedLabelIds.isEmpty {
            let labelsOk = await myTask.syncTaskLabels(taskId, selectedLabelIds)
            guard mounted() else { return }
            if !labelsOk {
                isBusy = false
                errorMsg = myTask.actionError ?? L10n.editTaskSaveFailed
                return
            }
        }
        guard mounted() else { return }
        isBusy = false
        goToStep(1)
    }

    private var hasDateConflict: Bool {
        if milestoneStart == nil && milestoneEnd == nil { return false }
        if let ms = milestoneStart, let s = startDate, s.isBefore(ms) { return true }
        if let me = milestoneEnd, let d = dueDate, d.isAfter(me) { return true }
        return false
    }

    private func nextFromProject() async {
        if projectId != nil && milestoneId == nil {
            errorMsg = L10n.taskMilestoneRequired
            return
        }

        isBusy = true
        let mounted = AppRouter.shared.mountedCheck()

        if let projectId {
            await projectProvider.fetchMembers(projectId)
            guard mounted() else { return }
            let projMembers = projectProvider.members
            availableUsers = projMembers.map { m in
                TaskMemberModel(
                    id: m.userId ?? m.id,
                    name: m.name,
                    email: m.email,
                    avatar: m.avatar
                )
            }
        } else {
            selectedMembers.removeAll()
            await loadAllUsers()
            guard mounted() else { return }
        }

        isBusy = false
        goToStep(2)
    }

    private func skipProject() async {
        projectId = nil
        projectName = nil
        milestoneId = nil
        milestoneStart = nil
        milestoneEnd = nil
        selectedMembers.removeAll()
        isBusy = true
        let mounted = AppRouter.shared.mountedCheck()
        await loadAllUsers()
        guard mounted() else { return }
        isBusy = false
        goToStep(2)
    }

    private func loadAllUsers() async {
        guard let createdTaskId else { return }
        isLoadingUsers = true
        let mounted = AppRouter.shared.mountedCheck()
        await myTask.fetchAvailableUsers(createdTaskId)
        guard mounted() else { return }
        let results = myTask.userSearchResults
        availableUsers = results
        isLoadingUsers = false
    }

    private func nextFromMembers() async {
        isBusy = true
        errorMsg = nil
        let entity = entityProvider.selectedEntity
        var ids: [Int] = []
        for m in selectedMembers where !ids.contains(m.id) {
            ids.append(m.id)
        }
        if let entity, !ids.contains(entity.id) { ids.append(entity.id) }
        ids.removeAll { createdMemberIds.contains($0) }

        let mounted = AppRouter.shared.mountedCheck()
        if !ids.isEmpty {
            let ok = await myTask.addTaskMembers(createdTaskId!, ids)
            guard mounted() else { return }
            if !ok {
                isBusy = false
                errorMsg = myTask.actionError ?? L10n.generalError
                return
            }
            createdMemberIds.formUnion(ids)
        }
        await finish()
    }

    private func finish() async {
        isFinishing = true
        let mounted = AppRouter.shared.mountedCheck()
        if let projectId, let createdTaskId {
            var data: [String: Any?] = ["project_id": projectId]
            if let milestoneId { data["milestone_id"] = milestoneId }
            let (ok, errMsg) = await myTask.updateTask(createdTaskId, data)
            guard mounted() else { return }
            if !ok {
                isFinishing = false
                isBusy = false
                errorMsg = errMsg ?? L10n.generalError
                return
            }
        }
        await myTask.fetchTasks()
        guard mounted() else { return }
        if let dialog = Presenter.topModal, dialog.isShown {
            dialog.pop()
        } else {
            AppRouter.shared.pop()
        }
        ScaffoldMessenger.shared.showSnackBar(
            SnackBar(
                backgroundColor: AppColors.successStrong,
                behavior: .floating,
                margin: EdgeInsets.all(16),
                radius: 12
            ) {
                HStack(spacing: 0) {
                    Icon(Icons.check_circle_rounded, size: 18, color: Colors.white)
                    Spacer().frame(width: 10)
                    Text(L10n.taskCreatedSuccess).style(nil)
                }
            }
        )
    }

    private func onClose() async {
        if isBusy || isFinishing { return }
        if let createdTaskId {
            let mounted = AppRouter.shared.mountedCheck()
            let confirm = await Presenter.showDialog {
                TaskFormDiscardDialog()
            } as? Bool
            if confirm != true || !mounted() { return }
            let ok = await myTask.deleteTask(createdTaskId)
            guard mounted() else { return }
            if !ok {
                let message = myTask.actionError ?? L10n.taskDeleteFailed
                AppRouter.shared.pop()
                ScaffoldMessenger.shared.showSnackBar(SnackBar(
                    backgroundColor: AppColors.errorStrong,
                    behavior: .floating
                ) {
                    Text(message).style(nil)
                })
                return
            }
        }
        AppRouter.shared.pop()
    }

    private func pickDate(_ isStart: Bool) async {
        taskFormUnfocus()
        let now = DateTime.now()
        let today = DateTime(now.year, now.month, now.day)

        let rangeFirst = milestoneStart ?? today.subtract(Duration(days: 365))
        let rangeLast = milestoneEnd ?? DateTime(today.year + 5)

        let first: DateTime
        let last: DateTime
        if isStart {
            first = rangeFirst
            last = rangeLast
        } else {
            first = startDate ?? rangeFirst
            last = rangeLast
        }

        let raw = (isStart ? startDate : dueDate) ?? (isStart ? today : (startDate ?? today))
        let initial = raw.isBefore(first) ? first : (raw.isAfter(last) ? last : raw)

        let picked = await Presenter.showDialog {
            TaskFormDatePickerDialog(initialDate: initial, firstDate: first, lastDate: last)
        } as? DateTime
        if let picked {
            if isStart {
                startDate = picked
                if let due = dueDate, due.isBefore(picked) { dueDate = nil }
            } else {
                dueDate = picked
            }
        }
    }

    private func pickTime(_ isStart: Bool) async {
        taskFormUnfocus()
        let picked = await Presenter.showDialog {
            TaskFormTimePickerDialog(
                title: isStart ? L10n.taskStartTimeLabel : L10n.taskDueTimeLabel,
                initialTime: isStart ? startTime : dueTime
            )
        } as? TaskFormTimeOfDay
        guard let picked else { return }
        if isStart {
            startTime = picked
        } else {
            dueTime = picked
        }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Colors.white : AppColors.textPrimary

        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: {
                        Text(L10n.createTask)
                            .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: fg))
                    },
                    leading: {
                        IconButtonView(
                            icon: Icons.close_rounded,
                            size: 22,
                            color: fg,
                            onPressed: (isBusy || isFinishing) ? nil : { Task { await onClose() } }
                        )
                    }
                )
            },
            body: {
                bodyContent(isDark)
            }
        )
        .popGestureDisabled()
        .onAppear { initState() }
        #if DEBUG
        .onAppear {
            if let s = DebugLaunch.consumeInt("AGLIFT_FORM_STEP") {
                DebugLaunch.after(3.0) { goToStep(s) }
            }
            if let fill = DebugLaunch.consumeInt("AGLIFT_FORM_FILL") {
                DebugLaunch.after(2.5) { debugFill(fill) }
            }
            if let pid = DebugLaunch.consumeInt("AGLIFT_FORM_MEMBERS") {
                DebugLaunch.after(3.5) { debugMembers(pid) }
            }
        }
        #endif
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
            focusedPage = step
            prunePages()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardVisible = false
            focusedPage = nil
            prunePages()
        }
    }

    @ViewBuilder
    private func bodyContent(_ isDark: Bool) -> some View {
        VStack(spacing: 0) {
            LinearProgressIndicator(
                value: Double(step + 1) / Double(kSteps.count),
                color: AppColors.primary,
                backgroundColor: isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200,
                minHeight: 3,
                borderRadius: 0
            )
            .frame(height: 3)

            StepBar(
                currentStep: step,
                isDark: isDark,
                errorSteps: (step > 0 && hasDateConflict) ? [0] : []
            )

            errorBannerSection

            pager(isDark)
                .frame(maxHeight: .infinity)

            BottomNav(
                step: step,
                isBusy: isBusy || isFinishing,
                isLast: step == kSteps.count - 1,
                isDark: isDark,
                isUpdate: createdTaskId != nil,
                onBack: step > 0 && !isBusy ? { goBack() } : nil,
                onNext: nextAction,
                onSkip: step == 1 && !isBusy ? { Task { await skipProject() } } : nil
            )
        }
    }

    private var nextAction: (() -> Void)? {
        if isBusy { return nil }
        switch step {
        case 0:
            return { Task { await nextFromHeader() } }
        case 1:
            return hasDateConflict ? nil : { Task { await nextFromProject() } }
        default:
            return { Task { await nextFromMembers() } }
        }
    }

    private var errorBannerSection: some View {
        let target: CGFloat = errorMsg != nil ? errorBannerHeight : 0
        return ZStack {
            if let errorMsg {
                ErrorBanner(message: errorMsg)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { errorBannerHeight = $0 }
                    .transition(.identity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: target)
        .clipped()
        .animation(.flutterEaseOut(0.22), value: target)
    }

    private func pager(_ isDark: Bool) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                ForEach(0..<kSteps.count, id: \.self) { i in
                    if alivePages.contains(i) {
                        page(i, isDark)
                            .frame(width: w, height: h)
                            .offset(x: (CGFloat(i) - pagePosition) * w)
                            .transition(.identity)
                    }
                }
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
        .clipped()
    }

    @ViewBuilder
    private func page(_ i: Int, _ isDark: Bool) -> some View {
        switch i {
        case 0:
            StepHeader(
                headingText: $headingText,
                descText: $descText,
                priority: priority,
                categoryId: categoryId,
                selectedLabelIds: selectedLabelIds,
                startDate: startDate,
                dueDate: dueDate,
                startTime: startTime,
                dueTime: dueTime,
                isDark: isDark,
                onPriorityChange: { p in
                    taskFormUnfocus()
                    priority = p
                },
                onCategoryChange: { id in
                    taskFormUnfocus()
                    categoryId = id
                },
                onLabelToggle: { id in
                    if let idx = selectedLabelIds.firstIndex(of: id) {
                        selectedLabelIds.remove(at: idx)
                    } else {
                        selectedLabelIds.append(id)
                    }
                },
                onPickDate: { isStart in Task { await pickDate(isStart) } },
                onPickTime: { isStart in Task { await pickTime(isStart) } }
            )
        case 1:
            StepProject(
                isDark: isDark,
                selectedProjectId: projectId,
                selectedProjectName: projectName,
                selectedMilestoneId: milestoneId,
                taskStartDate: startDate,
                taskDueDate: dueDate,
                onProjectChanged: { id, name in
                    projectId = id
                    projectName = name
                    milestoneId = nil
                    milestoneStart = nil
                    milestoneEnd = nil
                    selectedMembers.removeAll()
                },
                onMilestoneChanged: { id, msStart, msEnd in
                    milestoneId = id
                    milestoneStart = msStart
                    milestoneEnd = msEnd
                }
            )
        default:
            StepMembers(
                filterText: $memberFilterText,
                memberQuery: memberQuery,
                selectedMembers: selectedMembers,
                availableUsers: availableUsers,
                isLoadingUsers: isLoadingUsers,
                projectName: projectName,
                isDark: isDark,
                onQueryChanged: { q in memberQuery = q },
                onAddMember: { m in
                    if !selectedMembers.contains(where: { $0.id == m.id }) {
                        selectedMembers.append(m)
                    }
                },
                onRemoveMember: { id in
                    selectedMembers.removeAll { $0.id == id }
                }
            )
        }
    }
}

private struct TaskFormDiscardDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AlertDialogView(
            title: { Text(L10n.taskCancelTitle).style(nil) },
            content: { Text(L10n.taskFormDiscardConfirm).style(nil) },
            actions: {
                TextButtonView(onPressed: { modal?.pop(false) }) {
                    Text(L10n.back).style(nil)
                }
                TextButtonView(onPressed: { modal?.pop(true) }) {
                    Text(L10n.taskDeleteConfirm).style(TextStyle(color: AppGlass.of(colorScheme).textInk(AppColors.error)))
                }
            }
        )
    }
}

private struct TaskFormDatePickerDialog: View {
    let firstDate: DateTime
    let lastDate: DateTime

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var selected: Date

    init(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) {
        let first = DateTime(firstDate.year, firstDate.month, firstDate.day)
        let rawLast = DateTime(lastDate.year, lastDate.month, lastDate.day)
        let last = rawLast.isBefore(first) ? first : rawLast
        self.firstDate = first
        self.lastDate = last
        let initial = DateTime(initialDate.year, initialDate.month, initialDate.day)
        let clamped = initial.isBefore(first) ? first : (initial.isAfter(last) ? last : initial)
        _selected = State(initialValue: clamped.date)
    }

    private var headline: String {
        let dt = DateTime(date: selected)
        return L10n.languageCode == "id"
            ? DateFormat("EEE, d MMM", "id_ID").format(dt)
            : DateFormat("EEE, MMM d", "en_US").format(dt)
    }

    var body: some View {
        let isId = L10n.languageCode == "id"
        let isDarkTheme = colorScheme == .dark
        let onSurfaceVariant = isDarkTheme ? Colors.white : Colors.black
        DialogShell(
            backgroundColor: isDarkTheme ? Color(hex: 0xFF121212) : Colors.white,
            radius: 28,
            insetHorizontal: 16,
            insetVertical: 24,
            maxWidth: 360,
            minWidth: 280
        ) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 16)
                    Text(isId ? "Pilih tanggal" : "Select date")
                        .style(TextStyle.labelLarge.copyWith(color: onSurfaceVariant))
                    Spacer(minLength: 0)
                    Text(headline)
                        .style(TextStyle(fontSize: 32, fontWeight: .w400, fontFamily: .w400, color: onSurfaceVariant, letterSpacing: 0, height: 1.25))
                        .lineLimit(1)
                    Spacer().frame(height: 12)
                }
                .padding(.leading, 24)
                .padding(.trailing, 12)
                .frame(height: 120, alignment: .topLeading)
                FDivider(height: 1, color: onSurfaceVariant)
                DatePicker("", selection: $selected, in: firstDate.date...lastDate.date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                    .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop(nil) }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: {
                        let dt = DateTime(date: selected)
                        modal?.pop(DateTime(dt.year, dt.month, dt.day))
                    }) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets.fromLTRB(12, 0, 12, 12))
            }
        }
        .environment(\.colorScheme, isDarkTheme ? .dark : .light)
    }
}

private struct TaskFormTimePickerDialog: View {
    let title: String

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var selection: Date

    init(title: String, initialTime: TaskFormTimeOfDay) {
        self.title = title
        let now = DateTime.now()
        _selection = State(initialValue: DateTime(now.year, now.month, now.day, initialTime.hour, initialTime.minute).date)
    }

    private func confirm() {
        let c = DateTime.localCalendar.dateComponents([.hour, .minute], from: selection)
        modal?.pop(TaskFormTimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0))
    }

    var body: some View {
        let isId = L10n.languageCode == "id"
        let isDarkTheme = colorScheme == .dark
        let onSurface = isDarkTheme ? Colors.white : Colors.black
        DialogShell(
            backgroundColor: isDarkTheme ? Color(hex: 0xFF121212) : Colors.white,
            radius: 28,
            insetHorizontal: 16,
            insetVertical: 24,
            maxWidth: 328,
            minWidth: 280
        ) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .style(TextStyle.labelMedium.copyWith(color: onSurface))
                    .padding(EdgeInsets(top: 24, leading: 24, bottom: 20, trailing: 24))
                DatePicker("", selection: $selection, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                    .environment(\.locale, Locale(identifier: isId ? "id_ID" : "en_GB"))
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop(nil) }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: confirm) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets.fromLTRB(12, 0, 12, 12))
            }
        }
        .environment(\.colorScheme, isDarkTheme ? .dark : .light)
    }
}

private struct StepBar: View {
    let currentStep: Int
    let isDark: Bool
    var errorSteps: Set<Int> = []

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            ForEach(0..<kSteps.count, id: \.self) { i in
                StepCircle(
                    index: i,
                    current: currentStep,
                    meta: kSteps[i],
                    isDark: isDark,
                    hasError: errorSteps.contains(i)
                )
                .fixedSize()
                if i < kSteps.count - 1 {
                    StepLine(filled: currentStep > i)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(EdgeInsets.fromLTRB(20, 4, 20, 16))
        .animation(.easeOutCubic(0.3), value: currentStep)
        .animation(.easeOutCubic(0.3), value: errorSteps)
    }
}

private struct StepCircle: View {
    let index: Int
    let current: Int
    let meta: StepMeta
    let isDark: Bool
    var hasError = false

    var body: some View {
        let isDone = index < current
        let isActive = index == current
        let isFuture = index > current
        let isDoneError = isDone && hasError

        let outerSize: CGFloat = isActive ? 50 : 34
        let outerBorderWidth: CGFloat = isActive ? 3 : (isDoneError ? 2 : 0)
        let outerBorderColor: Color = isActive
            ? AppColors.primary.withValues(alpha: 0.25)
            : (isDoneError ? AppColors.error.withValues(alpha: 0.3) : Colors.transparent)
        let innerSize: CGFloat = min(isActive ? 42 : 34, outerSize - outerBorderWidth * 2)

        let innerFill: Color = isDoneError
            ? AppColors.error
            : isDone
                ? AppColors.success
                : isFuture
                    ? (isDark ? Color(hex: 0xFF2A2A44) : AppColors.grey100)
                    : Colors.transparent
        let innerBorder: Color = isFuture
            ? (isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300)
            : Colors.transparent
        let shadow: BoxShadow = isActive
            ? BoxShadow(color: AppColors.primary.withValues(alpha: 0.45), blurRadius: 12, offset: CGSize(width: 0, height: 4))
            : isDoneError
                ? BoxShadow(color: AppColors.error.withValues(alpha: 0.35), blurRadius: 8, offset: CGSize(width: 0, height: 3))
                : BoxShadow(color: Colors.transparent, blurRadius: 0, offset: .zero)

        let iconKey = isDoneError ? "error" : (isDone ? "done" : "icon\(index)")

        let labelColor: Color = isDoneError
            ? AppColors.error
            : index == current
                ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)
                : index < current
                    ? AppGlass.of(isDark ? .dark : .light).textInk(AppColors.success)
                    : AppGlass.of(isDark ? .dark : .light).ink2

        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .strokeBorder(outerBorderColor, lineWidth: outerBorderWidth)
                    .frame(width: outerSize, height: outerSize)
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [AppColors.primaryLight, AppColors.primaryDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .opacity(isActive ? 1 : 0)
                    Circle().fill(innerFill)
                    Circle().strokeBorder(innerBorder, lineWidth: 1)
                }
                .boxShadow(shadow)
                .frame(width: innerSize, height: innerSize)
                ZStack {
                    Group {
                        if isDoneError {
                            Icon(Icons.warning_rounded, size: 16, color: Colors.white)
                        } else if isDone {
                            Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        } else {
                            Icon(
                                meta.icon,
                                size: isActive ? 20 : 16,
                                color: isActive ? Colors.white : (isFuture ? AppGlass.of(isDark ? .dark : .light).ink2 : Colors.white)
                            )
                        }
                    }
                    .id(iconKey)
                    .transition(.opacity)
                }
                .animation(.linear(duration: 0.22), value: iconKey)
            }
            .frame(width: outerSize, height: outerSize)
            Spacer().frame(height: 4)
            Text(resolveStepLabel(meta.label))
                .style(TextStyle(
                    fontSize: AppFontSize.micro,
                    fontWeight: index == current ? .w700 : .w400,
                    color: labelColor
                ))
            if meta.skippable {
                Text("(\(L10n.optional.lowercased()))")
                    .style(TextStyle(fontSize: AppFontSize.micro, color: AppGlass.of(isDark ? .dark : .light).ink2))
            }
        }
    }
}

private struct StepLine: View {
    @Environment(\.colorScheme) private var colorScheme
    let filled: Bool

    var body: some View {
        ZStack {
            // Tema gelap: garis redup (grey300 di gelap justru paling terang).
            RoundedRectangle(cornerRadius: 2)
                .fill(colorScheme == .dark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300)
                .opacity(filled ? 0 : 1)
            RoundedRectangle(cornerRadius: 2)
                .fill(LinearGradient(
                    colors: [AppColors.success, AppColors.primary],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .opacity(filled ? 1 : 0)
        }
        .frame(height: 2)
        .animation(.linear(duration: 0.35), value: filled)
        .padding(.bottom, 16)
    }
}

private struct BottomNav: View {
    let step: Int
    let isBusy: Bool
    let isLast: Bool
    let isDark: Bool
    let isUpdate: Bool
    let onBack: (() -> Void)?
    let onNext: (() -> Void)?
    let onSkip: (() -> Void)?

    private var nextLabel: String {
        if isBusy { return L10n.processing }
        if isLast { return L10n.done }
        if step == 0 { return isUpdate ? L10n.updateAndContinue : L10n.createAndContinue }
        return L10n.next
    }

    var body: some View {
        HStack(spacing: 0) {
            if let onBack {
                BottomNavOutlinedButton(isDark: isDark, onPressed: onBack)
            } else {
                Spacer().frame(width: 4)
            }

            Spacer(minLength: 0)

            if let onSkip {
                TextButtonView(
                    foregroundColor: AppGlass.of(isDark ? .dark : .light).ink2,
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    onPressed: onSkip
                ) {
                    Text(L10n.skip).style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500))
                }
                .frame(minWidth: 64, minHeight: 48)
                Spacer().frame(width: 8)
            }

            BottomNavFilledButton(
                backgroundColor: isLast ? AppColors.success : AppColors.primary,
                foregroundColor: AppGlass.labelOn(isDark ? .dark : .light, isLast ? AppColors.success : AppColors.primary),
                onPressed: onNext,
                icon: {
                    if isBusy {
                        CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 14)
                    } else {
                        Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 16)
                    }
                },
                label: nextLabel
            )
        }
        .padding(EdgeInsets.fromLTRB(16, 12, 16, 12))
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            GlassSurface(
                borderRadius: .zero,
                fill: AppGlass.of(isDark ? .dark : .light).sheet,
                blur: 24,
                elevated: false
            ) {
                Color.clear
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct BottomNavOutlinedButton: View {
    let isDark: Bool
    let onPressed: () -> Void

    var body: some View {
        let fg = AppGlass.of(isDark ? .dark : .light).ink2
        Button(action: onPressed) {
            HStack(spacing: 8) {
                Icon(Icons.arrow_back_ios_new_rounded, size: 13)
                Text(L10n.back).style(TextStyle(fontSize: AppFontSize.body))
            }
            .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
            .iconTheme(color: fg, size: 18)
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
            .frame(minWidth: 64, minHeight: 40)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: 12))
        .frame(minHeight: 48)
    }
}

private struct BottomNavFilledButton<IconContent: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let backgroundColor: Color
    var foregroundColor: Color? = nil
    let onPressed: (() -> Void)?
    @ViewBuilder let icon: () -> IconContent
    let label: String

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let fg = enabled ? (foregroundColor ?? scheme.onPrimary) : scheme.onSurface.withValues(alpha: 0.38)
        Button {
            onPressed?()
        } label: {
            HStack(spacing: 8) {
                icon()
                Text(label).style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
            }
            .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
            .iconTheme(color: fg, size: 18)
            .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 12))
            .frame(minWidth: 64, minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(enabled ? backgroundColor : scheme.onSurface.withValues(alpha: 0.12))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: 12))
        .disabled(!enabled)
        .frame(minHeight: 48)
    }
}

private struct StepScrollPage<Content: View>: View {
    var dismissOnDrag = false
    @ViewBuilder let content: (@escaping EnsureVisible) -> Content

    @State private var viewportFrame: CGRect = .zero

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                content({ id, frame in
                    if frame.maxY > viewportFrame.maxY {
                        withAnimation(.flutterEaseOut(0.3)) {
                            proxy.scrollTo(id, anchor: .bottom)
                        }
                    }
                })
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(EdgeInsets.fromLTRB(16, 8, 16, 24))
            }
            .scrollDismissesKeyboard(dismissOnDrag ? .immediately : .never)
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { viewportFrame = $0 }
        }
    }
}

private struct StepHeader: View {
    @Binding var headingText: String
    @Binding var descText: String
    let priority: String
    let categoryId: Int?
    let selectedLabelIds: [Int]
    let startDate: DateTime?
    let dueDate: DateTime?
    let startTime: TaskFormTimeOfDay
    let dueTime: TaskFormTimeOfDay
    let isDark: Bool
    let onPriorityChange: (String) -> Void
    let onCategoryChange: (Int?) -> Void
    let onLabelToggle: (Int) -> Void
    let onPickDate: (Bool) -> Void
    let onPickTime: (Bool) -> Void

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let inputColor = isDark ? Colors.white : AppColors.textPrimary

        StepScrollPage(dismissOnDrag: true) { ensure in
            VStack(alignment: .leading, spacing: 0) {
                StepTitle(title: L10n.taskBasicInfo, subtitle: L10n.taskCreatedNote, isDark: isDark)
                Spacer().frame(height: 20)

                FieldLabel(label: L10n.taskTitleLabel, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $headingText,
                        decoration: InputDecoration(
                            hintText: L10n.taskTitleHint,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: inputColor),
                        textCapitalization: .sentences
                    )
                }

                Spacer().frame(height: 14)
                FieldLabel(label: L10n.taskDescription, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $descText,
                        decoration: InputDecoration(
                            hintText: L10n.taskDescriptionHint,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: inputColor),
                        textCapitalization: .sentences,
                        maxLines: 4,
                        minLines: 3
                    )
                }

                Spacer().frame(height: 16)
                FieldLabel(label: L10n.taskPriorityLabel, isDark: isDark)
                Spacer().frame(height: 8)
                PrioritySelector(selected: priority, isDark: isDark, onSelect: onPriorityChange)

                Spacer().frame(height: 16)
                FieldLabel(label: L10n.taskCategoryLabel, isDark: isDark)
                Spacer().frame(height: 6)
                categorySection(cardColor, ensure)

                if perm.can(AppPermissions.taskLabels) {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: 16)
                        FieldLabel(label: L10n.taskLabel, isDark: isDark)
                        Spacer().frame(height: 8)
                        LabelSearch(
                            labels: provider.labels,
                            selectedIds: selectedLabelIds,
                            isDark: isDark,
                            cardColor: cardColor,
                            isLoading: provider.isLoadingLabels,
                            error: provider.labelsError,
                            onRetry: { Task { await provider.fetchLabels(force: true) } },
                            onToggle: onLabelToggle,
                            ensureVisible: ensure
                        )
                    }
                }

                Spacer().frame(height: 16)
                FieldLabel(label: L10n.taskScheduleLabel, isDark: isDark)
                Spacer().frame(height: 8)
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        DatePickerBtn(
                            label: L10n.taskStart,
                            value: startDate,
                            isDark: isDark,
                            cardColor: cardColor,
                            onTap: { onPickDate(true) }
                        )
                        Spacer().frame(height: 8)
                        TimePickerBtn(
                            label: L10n.taskStartTimeLabel,
                            time: startTime,
                            isDark: isDark,
                            onTap: { onPickTime(true) }
                        )
                    }
                    .frame(maxWidth: .infinity)
                    Icon(Icons.arrow_forward_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)
                        .padding(.horizontal, 10)
                    VStack(spacing: 0) {
                        DatePickerBtn(
                            label: L10n.taskDeadline,
                            value: dueDate,
                            isDark: isDark,
                            cardColor: cardColor,
                            onTap: { onPickDate(false) }
                        )
                        Spacer().frame(height: 8)
                        TimePickerBtn(
                            label: L10n.taskDueTimeLabel,
                            time: dueTime,
                            isDark: isDark,
                            onTap: { onPickTime(false) }
                        )
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func categorySection(_ cardColor: Color, _ ensure: @escaping EnsureVisible) -> some View {
        if let err = provider.categoriesError, provider.categories.isEmpty, !provider.isLoadingCategories {
            HStack(spacing: 0) {
                Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.warning)
                Spacer().frame(width: 6)
                Text(err)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextButtonView(onPressed: { Task { await provider.fetchCategories(force: true) } }) {
                    Text(L10n.retry).style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
                }
                .frame(minWidth: 64, minHeight: 48)
            }
        } else {
            CategorySearch(
                categories: provider.categories,
                selectedId: categoryId,
                isDark: isDark,
                cardColor: cardColor,
                isLoading: provider.isLoadingCategories,
                onChanged: onCategoryChange,
                ensureVisible: ensure
            )
        }
    }
}

private struct StepProject: View {
    let isDark: Bool
    let selectedProjectId: Int?
    let selectedProjectName: String?
    let selectedMilestoneId: Int?
    let taskStartDate: DateTime?
    let taskDueDate: DateTime?
    let onProjectChanged: (Int?, String?) -> Void
    let onMilestoneChanged: (Int?, DateTime?, DateTime?) -> Void

    @Environment(ProjectViewModel.self) private var provider

    private func isDateOutsideRange(_ milestoneStart: DateTime?, _ milestoneEnd: DateTime?) -> Bool {
        if milestoneStart == nil && milestoneEnd == nil { return false }
        let start = taskStartDate
        let due = taskDueDate
        if start == nil && due == nil { return false }
        if let milestoneStart, let start, start.isBefore(milestoneStart) { return true }
        if let milestoneEnd, let due, due.isAfter(milestoneEnd) { return true }
        return false
    }

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let dateFmt = DateFormat("d MMM yyyy", AppDateFormatter.localeTag)

        let selectedMilestone = selectedMilestoneId == nil
            ? nil
            : provider.milestones.first { $0.id == selectedMilestoneId }
        let msStart = selectedMilestone?.startDate
        let msEnd = selectedMilestone?.endDate
        let dateWarn = isDateOutsideRange(msStart, msEnd)

        StepScrollPage { ensure in
            VStack(alignment: .leading, spacing: 0) {
                StepTitle(title: L10n.taskProjectStep, subtitle: L10n.taskProjectStepSubtitle, isDark: isDark)
                Spacer().frame(height: 20)

                FieldLabel(label: L10n.taskProjectLabel, isDark: isDark)
                Spacer().frame(height: 6)
                ProjectSearch(
                    projects: provider.projects,
                    selectedId: selectedProjectId,
                    selectedName: selectedProjectName,
                    isDark: isDark,
                    cardColor: cardColor,
                    isLoading: provider.isLoading,
                    onChanged: { id, name in
                        onProjectChanged(id, name)
                        if let id { Task { await provider.fetchMilestones(id) } }
                    },
                    ensureVisible: ensure
                )

                if selectedProjectId != nil {
                    Spacer().frame(height: 16)
                    HStack(spacing: 0) {
                        FieldLabel(label: L10n.taskMilestoneLabel, isDark: isDark)
                        Spacer().frame(width: 4)
                        Text("*").style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: AppColors.error))
                    }
                    Spacer().frame(height: 6)
                    if provider.isLoadingMilestones {
                        LoadingBox(isDark: isDark, cardColor: cardColor, label: L10n.taskMilestoneLoading)
                    } else {
                        MilestoneSelector(
                            milestones: provider.milestones,
                            selectedId: selectedMilestoneId,
                            isDark: isDark,
                            cardColor: cardColor,
                            onChanged: onMilestoneChanged
                        )
                    }
                }

                if dateWarn {
                    Spacer().frame(height: 14)
                    HStack(alignment: .top, spacing: 0) {
                        Icon(Icons.error_rounded, size: 14, color: AppColors.error)
                        Spacer().frame(width: 8)
                        Text(L10n.taskDateOutsideMilestone(
                            "\(msStart.map { dateFmt.format($0) } ?? "?")"
                            + " – "
                            + "\(msEnd.map { dateFmt.format($0) } ?? "?")"
                        ))
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.error), height: 1.4))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 10))
                    .padding(1)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(AppColors.error.withValues(alpha: isDark ? 0.12 : 0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(AppColors.error.withValues(alpha: 0.3), lineWidth: 1)
                    )
                }

                Spacer().frame(height: 16)
                HStack(alignment: .top, spacing: 0) {
                    Icon(Icons.info_outline_rounded, size: 14, color: AppColors.info)
                    Spacer().frame(width: 8)
                    Text(L10n.taskProjectSkipHint)
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.info), height: 1.4))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 10))
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppColors.info.withValues(alpha: isDark ? 0.1 : 0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(AppColors.info.withValues(alpha: 0.2), lineWidth: 1)
                )
            }
        }
    }
}

private struct ProjectSearch: View {
    let projects: [ProjectModel]
    let selectedId: Int?
    let selectedName: String?
    let isDark: Bool
    let cardColor: Color
    let isLoading: Bool
    let onChanged: (Int?, String?) -> Void
    let ensureVisible: EnsureVisible

    @State private var ctrlText = ""
    @State private var isOpen = false
    @State private var query = ""
    @State private var dropdownFrame: CGRect = .zero
    @FocusState private var searchFocused: Bool

    private static let dropdownId = "taskFormProjectDropdown"

    private var filtered: [ProjectModel] {
        if query.isEmpty { return projects }
        let q = query.lowercased()
        return projects.filter { $0.projectName.lowercased().contains(q) }
    }

    private func open() {
        isOpen = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if isOpen { ensureVisible(ProjectSearch.dropdownId, dropdownFrame) }
        }
    }

    private func select(_ id: Int?, _ name: String?) {
        isOpen = false
        query = ""
        ctrlText = ""
        onChanged(id, name)
    }

    var body: some View {
        if isLoading && projects.isEmpty {
            LoadingBox(isDark: isDark, cardColor: cardColor, label: L10n.taskProjectLoading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                InputBox(isDark: isDark, cardColor: cardColor) {
                    HStack(spacing: 0) {
                        Icon(Icons.folder_outlined, size: 16,
                             color: selectedId != nil ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                        Spacer().frame(width: 8)
                        Text(selectedName ?? L10n.taskProjectPlaceholder)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                color: selectedId != nil
                                    ? (isDark ? Colors.white : AppColors.textPrimary)
                                    : AppGlass.of(isDark ? .dark : .light).ink2
                            ))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if selectedId != nil {
                            Icon(Icons.close_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)
                                .tapZone(AppTouch.min) { select(nil, nil) }
                        } else {
                            Icon(
                                isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppGlass.of(isDark ? .dark : .light).ink2
                            )
                        }
                    }
                    .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
                }
                .contentShape(Rectangle())
                .pressable {
                    if isOpen {
                        isOpen = false
                        ctrlText = ""
                        query = ""
                    } else {
                        open()
                    }
                }

                if isOpen {
                    Spacer().frame(height: 6)
                    DropdownPanel(
                        maxHeight: 260,
                        isDark: isDark,
                        cardColor: cardColor,
                        hintText: L10n.taskProjectSearch,
                        text: $ctrlText,
                        focus: $searchFocused,
                        onChanged: { v in query = v }
                    ) {
                        ForEach(filtered) { p in
                            ProjectTile(
                                name: p.projectName,
                                isSelected: selectedId == p.id,
                                isDark: isDark,
                                onTap: { select(p.id, p.projectName) }
                            )
                        }
                        if filtered.isEmpty {
                            DropdownEmpty(text: L10n.taskProjectNotFound)
                        }
                    }
                    .id(ProjectSearch.dropdownId)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { dropdownFrame = $0 }
                }
            }
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.environment["AGLIFT_FORM_OPEN"] == "project" {
                    DebugLaunch.after(3.0) {
                        if isOpen { return }
                        open()
                        for delay in [1.2, 2.6, 4.2, 6.0, 8.0] {
                            DebugLaunch.after(delay) {
                                searchFocused = false
                                DebugLaunch.after(0.5) { ensureVisible(ProjectSearch.dropdownId, dropdownFrame) }
                            }
                        }
                    }
                }
            }
            #endif
        }
    }
}

private struct ProjectTile: View {
    let name: String
    let isSelected: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 8, onTap: onTap) {
            HStack(spacing: 0) {
                Icon(Icons.folder_rounded, size: 14,
                     color: isSelected ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                Spacer().frame(width: 10)
                Text(name)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isSelected ? .w600 : .w400,
                        color: isSelected
                            ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)
                            : (isDark ? Colors.white : AppColors.textPrimary)
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Icon(Icons.check_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                }
            }
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
        }
    }
}

private struct MilestoneSelector: View {
    let milestones: [MilestoneModel]
    let selectedId: Int?
    let isDark: Bool
    let cardColor: Color
    let onChanged: (Int?, DateTime?, DateTime?) -> Void

    var body: some View {
        if milestones.isEmpty {
            Text(L10n.taskMilestoneNone)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    color: isDark ? Colors.white.withValues(alpha: 0.4) : AppColors.textSecondary
                ))
        } else {
            Wrap(spacing: 8, runSpacing: 8) {
                ForEach(milestones) { m in
                    MaxWidthBox(maxWidth: 220) {
                        milestonePill(m)
                    }
                }
            }
        }
    }

    private func milestonePill(_ m: MilestoneModel) -> some View {
        let isSelected = selectedId == m.id
        let borderWidth: CGFloat = isSelected ? 1.5 : 1
        return HStack(spacing: 0) {
            Icon(Icons.flag_rounded, size: 13,
                 color: isSelected ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
            Spacer().frame(width: 6)
            Text(m.milestoneTitle)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: isSelected ? .w700 : .w500,
                    color: isSelected
                        ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)
                        : (isDark ? Colors.white.withValues(alpha: 0.8) : AppColors.textPrimary)
                ))
                .lineLimit(1)
                .truncationMode(.tail)
            if isSelected {
                Spacer().frame(width: 6)
                Icon(Icons.check_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
            }
        }
        .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 8))
        .padding(borderWidth)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(isSelected
                        ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
                        : cardColor)
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(
                        isSelected
                            ? AppColors.primary.withValues(alpha: 0.5)
                            : (isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200),
                        lineWidth: borderWidth
                    )
            }
            .animation(.linear(duration: 0.15), value: isSelected)
        )
        .contentShape(Rectangle())
        .pressable(haptic: .selection) {
            if isSelected {
                onChanged(nil, nil, nil)
            } else {
                onChanged(m.id, m.startDate, m.endDate)
            }
        }
    }
}

private struct MaxWidthBox<Content: View>: View {
    let maxWidth: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        MaxWidthLayout(maxWidth: maxWidth) { content() }
    }
}

private struct MaxWidthLayout: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let limit = min(maxWidth, proposal.width ?? maxWidth)
        let ideal = child.sizeThatFits(.unspecified)
        if ideal.width <= limit { return ideal }
        return child.sizeThatFits(ProposedViewSize(width: limit, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct StepMembers: View {
    @Binding var filterText: String
    let memberQuery: String
    let selectedMembers: [TaskMemberModel]
    let availableUsers: [TaskMemberModel]
    let isLoadingUsers: Bool
    let projectName: String?
    let isDark: Bool
    let onQueryChanged: (String) -> Void
    let onAddMember: (TaskMemberModel) -> Void
    let onRemoveMember: (Int) -> Void

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let q = memberQuery.lowercased()
        let filtered = memberQuery.isEmpty
            ? availableUsers
            : availableUsers.filter { u in
                u.name.lowercased().contains(q) || (u.email?.lowercased().contains(q) ?? false)
            }
        let available = filtered.filter { u in !selectedMembers.contains { $0.id == u.id } }

        StepScrollPage { _ in
            VStack(alignment: .leading, spacing: 0) {
                StepTitle(
                    title: L10n.taskAddMember,
                    subtitle: projectName.map { L10n.taskMemberFromProject($0) } ?? L10n.taskMemberRequired,
                    isDark: isDark
                )
                Spacer().frame(height: 20)

                if !selectedMembers.isEmpty {
                    FieldLabel(label: L10n.taskSelectedMembers(selectedMembers.count), isDark: isDark)
                    Spacer().frame(height: 8)
                    Wrap(spacing: 8, runSpacing: 8) {
                        ForEach(selectedMembers) { m in
                            MemberChip(member: m, isDark: isDark, onRemove: { onRemoveMember(m.id) })
                        }
                    }
                    Spacer().frame(height: 16)
                }

                FieldLabel(label: L10n.taskSearchMember, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $filterText,
                        decoration: InputDecoration(
                            hintText: L10n.taskSearchMemberHint,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                            prefixIcon: AnyView(Icon(Icons.search_rounded, size: 18, color: AppGlass.of(isDark ? .dark : .light).ink2)),
                            suffixIcon: memberQuery.isEmpty ? nil : AnyView(
                                IconButtonView(
                                    icon: Icons.close_rounded,
                                    size: 16,
                                    color: AppGlass.of(isDark ? .dark : .light).ink2,
                                    onPressed: {
                                        filterText = ""
                                        onQueryChanged("")
                                    }
                                )
                            ),
                            contentPadding: EdgeInsets.symmetric(horizontal: 0, vertical: 12)
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        onChanged: onQueryChanged
                    )
                }
                Spacer().frame(height: 10)

                if isLoadingUsers {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else if !available.isEmpty {
                    ForEach(available) { u in
                        UserResultTile(member: u, isDark: isDark, cardColor: cardColor, onTap: { onAddMember(u) })
                    }
                } else {
                    Text(
                        !memberQuery.isEmpty
                            ? L10n.editTaskMembersUserNotFound
                            : availableUsers.isEmpty
                                ? L10n.subTaskNoMembers
                                : L10n.editTaskMembersAllAdded
                    )
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                }

                if selectedMembers.isEmpty {
                    HStack(spacing: 0) {
                        Icon(Icons.info_outline_rounded, size: 15, color: AppColors.info)
                        Spacer().frame(width: 8)
                        Text(L10n.taskMemberAutoAdd)
                            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.info)))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(EdgeInsets.all(12))
                    .padding(1)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(AppColors.info.withValues(alpha: 0.07))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(AppColors.info.withValues(alpha: 0.2), lineWidth: 1)
                    )
                    .padding(.top, 12)
                }
            }
        }
    }
}

private struct StepTitle: View {
    let title: String
    let subtitle: String
    let isDark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .style(TextStyle(
                    fontSize: AppFontSize.heading,
                    fontWeight: .w700,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
            Spacer().frame(height: 4)
            Text(subtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: isDark ? AppGlass.dark.ink2 : AppColors.textSecondary, height: 1.4))
        }
    }
}

private struct FieldLabel: View {
    let label: String
    let isDark: Bool

    var body: some View {
        Text(label)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: .w600,
                color: isDark ? Colors.white70 : AppColors.textSecondary
            ))
    }
}

private struct InputBox<Content: View>: View {
    let isDark: Bool
    let cardColor: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        GlassSurface(borderRadius: .circular(12)) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct LoadingBox: View {
    let isDark: Bool
    let cardColor: Color
    let label: String

    var body: some View {
        InputBox(isDark: isDark, cardColor: cardColor) {
            HStack(spacing: 0) {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 14)
                Spacer().frame(width: 10)
                Text(label)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 14))
        }
    }
}

private struct ErrorBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String

    var body: some View {
        HStack(spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 15, color: AppColors.error)
            Spacer().frame(width: 8)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).chipInk(AppColors.error)))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets.all(10))
        .padding(1)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 10).fill(AppColors.error.withValues(alpha: 0.1)))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(AppColors.error.withValues(alpha: 0.3), lineWidth: 1)
        )
        .padding(EdgeInsets.fromLTRB(16, 0, 16, 8))
    }
}

private struct PrioritySelector: View {
    let selected: String
    let isDark: Bool
    let onSelect: (String) -> Void

    private static let priorities = ["low", "medium", "high"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PrioritySelector.priorities, id: \.self) { p in
                let isActive = selected == p
                let color = PriorityUtils.colorOf(p)
                let borderWidth: CGFloat = isActive ? 1.5 : 1
                VStack(spacing: 0) {
                    Icon(PriorityUtils.iconOf(p), size: 16, color: isActive ? AppGlass.of(isDark ? .dark : .light).chipInk(color) : AppGlass.of(isDark ? .dark : .light).ink2)
                    Spacer().frame(height: 4)
                    Text(PriorityUtils.labelOf(p))
                        .style(TextStyle(
                            fontSize: AppFontSize.caption,
                            fontWeight: isActive ? .w700 : .w500,
                            color: isActive ? AppGlass.of(isDark ? .dark : .light).chipInk(color) : AppGlass.of(isDark ? .dark : .light).ink2
                        ))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .padding(borderWidth)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(isActive
                                ? color.withValues(alpha: isDark ? 0.22 : 0.12)
                                : AppGlass.of(isDark ? .dark : .light).fill)
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(
                                isActive ? color.withValues(alpha: 0.5)
                                    : AppGlass.of(isDark ? .dark : .light).sep,
                                lineWidth: borderWidth
                            )
                    }
                    .animation(.linear(duration: 0.18), value: isActive)
                )
                .contentShape(Rectangle())
                .pressable(haptic: .selection) { onSelect(p) }
                .padding(.trailing, p != "high" ? 8 : 0)
            }
        }
    }
}

private struct DropdownPanel<Rows: View>: View {
    let maxHeight: CGFloat
    let isDark: Bool
    let cardColor: Color
    let hintText: String
    @Binding var text: String
    var focus: FocusState<Bool>.Binding
    let onChanged: (String) -> Void
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        VStack(spacing: 0) {
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                    prefixIcon: AnyView(Icon(Icons.search_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)),
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.06) : AppColors.grey100,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                    border: .outline(radius: 8, color: nil, width: 0),
                    isDense: true
                ),
                style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                focus: focus,
                onChanged: onChanged
            )
            .padding(EdgeInsets.fromLTRB(12, 10, 12, 6))
            FDivider(height: 1)
            ScrollView {
                VStack(spacing: 0) {
                    rows()
                }
                .padding(.vertical, 4)
            }
            .scrollDismissesKeyboard(.never)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(height: maxHeight - 2, alignment: .top)
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardColor)
                .boxShadow([BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                    blurRadius: 12,
                    offset: CGSize(width: 0, height: 4)
                )])
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200, lineWidth: 1)
        )
        .onAppear {
            DispatchQueue.main.async { focus.wrappedValue = true }
        }
    }
}

private struct DropdownEmpty: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String

    var body: some View {
        Text(text)
            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets.all(16))
    }
}

private struct CategorySearch: View {
    let categories: [TaskCategoryModel]
    let selectedId: Int?
    let isDark: Bool
    let cardColor: Color
    let isLoading: Bool
    let onChanged: (Int?) -> Void
    let ensureVisible: EnsureVisible

    @State private var ctrlText = ""
    @State private var isOpen = false
    @State private var query = ""
    @State private var dropdownFrame: CGRect = .zero
    @FocusState private var searchFocused: Bool

    private static let dropdownId = "taskFormCategoryDropdown"

    private var filtered: [TaskCategoryModel] {
        query.isEmpty
            ? categories
            : categories.filter { $0.name.lowercased().contains(query.lowercased()) }
    }

    private var selectedName: String? {
        guard let selectedId else { return nil }
        return categories.first { $0.id == selectedId }?.name
    }

    private func open() {
        isOpen = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if isOpen { ensureVisible(CategorySearch.dropdownId, dropdownFrame) }
        }
    }

    private func select(_ id: Int?) {
        isOpen = false
        query = ""
        ctrlText = ""
        onChanged(id)
    }

    var body: some View {
        if isLoading {
            LoadingBox(isDark: isDark, cardColor: cardColor, label: L10n.taskLoadingCategories)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                InputBox(isDark: isDark, cardColor: cardColor) {
                    HStack(spacing: 0) {
                        Icon(Icons.label_outline_rounded, size: 16,
                             color: selectedId != nil ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                        Spacer().frame(width: 8)
                        Text(selectedName ?? L10n.taskNoCategory)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                color: selectedId != nil
                                    ? (isDark ? Colors.white : AppColors.textPrimary)
                                    : AppGlass.of(isDark ? .dark : .light).ink2
                            ))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if selectedId != nil {
                            Icon(Icons.close_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)
                                .tapZone(AppTouch.min) { select(nil) }
                        } else {
                            Icon(
                                isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppGlass.of(isDark ? .dark : .light).ink2
                            )
                        }
                    }
                    .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
                }
                .contentShape(Rectangle())
                .pressable {
                    if isOpen {
                        isOpen = false
                        ctrlText = ""
                        query = ""
                    } else {
                        open()
                    }
                }

                if isOpen {
                    Spacer().frame(height: 6)
                    DropdownPanel(
                        maxHeight: 240,
                        isDark: isDark,
                        cardColor: cardColor,
                        hintText: L10n.taskSearchCategory,
                        text: $ctrlText,
                        focus: $searchFocused,
                        onChanged: { v in query = v }
                    ) {
                        CategoryTile(
                            label: L10n.taskNoCategory,
                            isSelected: selectedId == nil,
                            isDark: isDark,
                            onTap: { select(nil) },
                            isNone: true
                        )
                        ForEach(filtered) { c in
                            CategoryTile(
                                label: c.name,
                                isSelected: selectedId == c.id,
                                isDark: isDark,
                                onTap: { select(c.id) }
                            )
                        }
                        if filtered.isEmpty {
                            DropdownEmpty(text: L10n.taskNoCategoryFound)
                        }
                    }
                    .id(CategorySearch.dropdownId)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { dropdownFrame = $0 }
                }
            }
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.environment["AGLIFT_FORM_OPEN"] == "category" {
                    DebugLaunch.after(4.0) {
                        if isOpen { return }
                        open()
                        for delay in [1.2, 2.6, 4.2, 6.0, 8.0] {
                            DebugLaunch.after(delay) {
                                searchFocused = false
                                DebugLaunch.after(0.5) { ensureVisible(CategorySearch.dropdownId, dropdownFrame) }
                            }
                        }
                    }
                }
            }
            #endif
        }
    }
}

private struct CategoryTile: View {
    let label: String
    let isSelected: Bool
    let isDark: Bool
    let onTap: () -> Void
    var isNone = false

    var body: some View {
        InkWell(radius: 8, onTap: onTap) {
            HStack(spacing: 0) {
                Icon(isNone ? Icons.remove_circle_outline_rounded : Icons.label_rounded, size: 14,
                     color: isSelected ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                Spacer().frame(width: 10)
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isSelected ? .w600 : .w400,
                        color: isSelected
                            ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)
                            : isNone
                                ? AppGlass.of(isDark ? .dark : .light).ink2
                                : (isDark ? Colors.white : AppColors.textPrimary)
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Icon(Icons.check_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                }
            }
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
        }
    }
}

private struct DatePickerBtn: View {
    let label: String
    let value: DateTime?
    let isDark: Bool
    let cardColor: Color
    let onTap: () -> Void

    var body: some View {
        let hasValue = value != nil
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .style(TextStyle(
                    fontSize: AppFontSize.micro,
                    fontWeight: .w600,
                    color: hasValue ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2
                ))
            Spacer().frame(height: 4)
            HStack(spacing: 0) {
                Icon(Icons.calendar_today_rounded, size: 13,
                     color: hasValue ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                Spacer().frame(width: 4)
                Text(value.map { DateFormat("d MMM yyyy", AppDateFormatter.localeTag).format($0) } ?? L10n.projectPickDate)
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        fontWeight: hasValue ? .w600 : .w400,
                        color: hasValue ? (isDark ? Colors.white : AppColors.textPrimary) : AppGlass.of(isDark ? .dark : .light).ink2
                    ))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(EdgeInsets.all(12))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(hasValue ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06) : cardColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    hasValue ? AppColors.primary.withValues(alpha: 0.4)
                        : AppGlass.of(isDark ? .dark : .light).sep,
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .pressable { onTap() }
    }
}

private struct TimePickerBtn: View {
    let label: String
    let time: TaskFormTimeOfDay
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let text = time.hhmm
        HStack(spacing: 0) {
            Icon(Icons.access_time_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
            Spacer().frame(width: 4)
            Text(text)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
        }
        .padding(.horizontal, 12)
        .padding(1)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(AppColors.primary.withValues(alpha: 0.4), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .pressable { onTap() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(text)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onTap() }
    }
}

private struct MemberChip: View {
    let member: TaskMemberModel
    let isDark: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            MiniAvatar(name: member.name)
            Spacer().frame(width: 6)
            Text(member.name)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)))
            Spacer().frame(width: 6)
            Icon(Icons.close_rounded, size: 14, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
                .tapZone { onRemove() }
        }
        .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 6))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1)
        )
    }
}

private struct UserResultTile: View {
    let member: TaskMemberModel
    let isDark: Bool
    let cardColor: Color
    let onTap: () -> Void

    var body: some View {
        GlassSurface(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: .only(bottom: 8),
            borderRadius: .circular(12)
        ) {
            HStack(spacing: 0) {
                MiniAvatar(name: member.name, size: 36)
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text(member.name)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? Colors.white : AppColors.textPrimary
                        ))
                    if let email = member.email {
                        Text(email)
                            .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Icon(Icons.add_circle_outline_rounded, size: 20, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
            }
        }
        .contentShape(Rectangle())
        .pressable(scale: true) { onTap() }
    }
}

private struct LabelSearch: View {
    let labels: [LabelModel]
    let selectedIds: [Int]
    let isDark: Bool
    let cardColor: Color
    let isLoading: Bool
    let error: String?
    let onRetry: () -> Void
    let onToggle: (Int) -> Void
    let ensureVisible: EnsureVisible

    @State private var ctrlText = ""
    @State private var isOpen = false
    @State private var query = ""
    @State private var dropdownFrame: CGRect = .zero
    @FocusState private var searchFocused: Bool

    private static let dropdownId = "taskFormLabelDropdown"

    private func open() {
        isOpen = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if isOpen { ensureVisible(LabelSearch.dropdownId, dropdownFrame) }
        }
    }

    private var filtered: [LabelModel] {
        query.isEmpty
            ? labels
            : labels.filter { $0.labelName.lowercased().contains(query.lowercased()) }
    }

    private var selectedLabels: [LabelModel] {
        labels.filter { selectedIds.contains($0.id) }
    }

    var body: some View {
        if isLoading {
            LoadingBox(isDark: isDark, cardColor: cardColor, label: L10n.labelLoading)
        } else if let error, labels.isEmpty {
            HStack(spacing: 0) {
                Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.warning)
                Spacer().frame(width: 6)
                Text(error)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextButtonView(onPressed: onRetry) {
                    Text(L10n.retry).style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
                }
                .frame(minWidth: 64, minHeight: 48)
            }
        } else if labels.isEmpty {
            Text(L10n.labelEmpty)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    color: isDark ? Colors.white.withValues(alpha: 0.4) : AppColors.textSecondary
                ))
        } else {
            content
        }
    }

    private var content: some View {
        let selected = selectedLabels
        return VStack(alignment: .leading, spacing: 0) {
            if !selected.isEmpty {
                Wrap(spacing: 6, runSpacing: 6) {
                    ForEach(selected) { label in
                        LabelPill(
                            label: label,
                            color: taskFormParseColor(label.color),
                            isDark: isDark,
                            onRemove: { onToggle(label.id) }
                        )
                    }
                }
                Spacer().frame(height: 8)
            }
            InputBox(isDark: isDark, cardColor: cardColor) {
                HStack(spacing: 0) {
                    Icon(Icons.sell_outlined, size: 16,
                         color: !selected.isEmpty ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                    Spacer().frame(width: 8)
                    Text(selected.isEmpty ? L10n.editTaskLabelHint : L10n.editTaskLabelAddMore)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            color: !selected.isEmpty
                                ? (isDark ? Colors.white.withValues(alpha: 0.7) : AppColors.textSecondary)
                                : AppGlass.of(isDark ? .dark : .light).ink2
                        ))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Icon(
                        isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppGlass.of(isDark ? .dark : .light).ink2
                    )
                }
                .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
            }
            .contentShape(Rectangle())
            .pressable {
                if isOpen {
                    isOpen = false
                    ctrlText = ""
                    query = ""
                } else {
                    open()
                }
            }

            if isOpen {
                Spacer().frame(height: 6)
                DropdownPanel(
                    maxHeight: 240,
                    isDark: isDark,
                    cardColor: cardColor,
                    hintText: L10n.editTaskLabelSearch,
                    text: $ctrlText,
                    focus: $searchFocused,
                    onChanged: { v in query = v }
                ) {
                    ForEach(filtered) { label in
                        LabelTile(
                            label: label,
                            color: taskFormParseColor(label.color),
                            isSelected: selectedIds.contains(label.id),
                            isDark: isDark,
                            onTap: { onToggle(label.id) }
                        )
                    }
                    if filtered.isEmpty {
                        DropdownEmpty(text: L10n.labelNotFound)
                    }
                }
                .id(LabelSearch.dropdownId)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { dropdownFrame = $0 }
            }
        }
    }
}

private struct LabelPill: View {
    let label: LabelModel
    let color: Color
    let isDark: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Circle().fill(color).frame(width: 7, height: 7)
            Spacer().frame(width: 4)
            Text(label.labelName)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: AppGlass.of(isDark ? .dark : .light).chipInk(color)
                ))
            Spacer().frame(width: 4)
            Icon(Icons.close_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).chipInk(color).withValues(alpha: 0.7))
                .tapZone { onRemove() }
        }
        .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(color.withValues(alpha: isDark ? 0.22 : 0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(color.withValues(alpha: 0.45), lineWidth: 1)
        )
    }
}

private struct LabelTile: View {
    let label: LabelModel
    let color: Color
    let isSelected: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 8, onTap: onTap) {
            HStack(spacing: 0) {
                Circle().fill(color).frame(width: 10, height: 10)
                Spacer().frame(width: 10)
                Text(label.labelName)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isSelected ? .w600 : .w400,
                        color: isSelected
                            ? (isDark ? Colors.white : AppColors.textPrimary)
                            : (isDark ? Colors.white.withValues(alpha: 0.8) : AppColors.textPrimary)
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Icon(Icons.check_rounded, size: 16, color: color)
                }
            }
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
        }
    }
}

private struct MiniAvatar: View {
    let name: String
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(
                    colors: [AppColors.primaryLight, AppColors.primaryDark],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            Text(name.isEmpty ? "?" : String(name.prefix(1)).uppercased())
                .style(TextStyle(fontSize: size * 0.4, fontWeight: .w700, color: Colors.white))
        }
        .frame(width: size, height: size)
    }
}
