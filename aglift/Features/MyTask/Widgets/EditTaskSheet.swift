import SwiftUI

func showEditTaskSheet(_ task: TaskModel) async -> Bool {
    let result = await Presenter.showModalBottomSheet(
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        enableDrag: false,
        topRadius: 0
    ) {
        EditTaskSheetView(task: task)
    }
    return (result as? Bool) ?? false
}

private struct EditSheetTimeOfDay: Equatable {
    let hour: Int
    let minute: Int

    var minutes: Int { hour * 60 + minute }
    var hhmm: String { "\(String(format: "%02d", hour)):\(String(format: "%02d", minute))" }

    static func parse(_ raw: String?) -> EditSheetTimeOfDay? {
        let parts = (raw ?? "").split(separator: ":", omittingEmptySubsequences: false)
        if parts.count < 2 { return nil }
        guard let h = Int(parts[0].trimmingCharacters(in: .whitespacesAndNewlines)),
              let m = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        return EditSheetTimeOfDay(hour: h, minute: m)
    }
}

private struct EditTaskSheetView: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    let task: TaskModel

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize

    @State private var headingText: String
    @State private var descText: String
    @State private var memberQueryText = ""

    @State private var priority: String
    @State private var startDate: DateTime?
    @State private var dueDate: DateTime?
    @State private var startTime: EditSheetTimeOfDay
    @State private var dueTime: EditSheetTimeOfDay
    @State private var categoryId: Int?
    @State private var initialCategoryId: Int?
    @State private var categoryPreselected = false
    @State private var labelIds: [Int]

    @State private var displayMembers: [TaskMemberModel]
    @State private var membersToRemove: [Int] = []
    @State private var membersToAdd: [TaskMemberModel] = []
    @State private var showMemberSearch = false
    @State private var memberQuery = ""

    @State private var scrollProxy: ScrollViewProxy?
    @State private var sheetSize: CGFloat = 0.9
    @State private var memberListHeight: CGFloat = 0

    @State private var isSaving = false
    @State private var errorMsg: String?

    private static let dateFmt = DateFormat("yyyy-MM-dd")
    private static let nullStartTime = EditSheetTimeOfDay(hour: 0, minute: 0)
    private static let nullDueTime = EditSheetTimeOfDay(hour: 23, minute: 59)
    private static let bottomAnchor = "editTaskSheetBottom"

    init(task: TaskModel) {
        self.task = task
        _headingText = State(initialValue: task.heading)
        _descText = State(initialValue: htmlToPlainText(task.description))
        _priority = State(initialValue: task.priority)
        _startDate = State(initialValue: EditTaskSheetView.dateOnly(task.startDateTime))
        _dueDate = State(initialValue: EditTaskSheetView.dateOnly(task.dueDateTime))
        _startTime = State(initialValue: EditTaskSheetView.origStartTime(task))
        _dueTime = State(initialValue: EditTaskSheetView.origDueTime(task))
        _labelIds = State(initialValue: task.labels.map { $0.id })
        _displayMembers = State(initialValue: task.members)
        _categoryId = State(initialValue: task.categoryId)
        _initialCategoryId = State(initialValue: task.categoryId)
    }

    private var mounted: Bool { modal?.isShown ?? true }

    private static func dateOnly(_ dt: DateTime?) -> DateTime? {
        guard let dt else { return nil }
        return DateTime(dt.year, dt.month, dt.day)
    }

    private static func origStartTime(_ t: TaskModel) -> EditSheetTimeOfDay {
        EditSheetTimeOfDay.parse(t.startTime) ?? nullStartTime
    }

    private static func origDueTime(_ t: TaskModel) -> EditSheetTimeOfDay {
        EditSheetTimeOfDay.parse(t.dueTime) ?? nullDueTime
    }

    private var isScheduleDirty: Bool {
        let t = task
        return startDate != EditTaskSheetView.dateOnly(t.startDateTime) ||
            dueDate != EditTaskSheetView.dateOnly(t.dueDateTime) ||
            startTime != EditTaskSheetView.origStartTime(t) ||
            dueTime != EditTaskSheetView.origDueTime(t)
    }

    private func onAppearFetch() {
        #if DEBUG
        if debugEnvFlag("AGLIFT_EDIT_PICKER") || debugEnvFlag("AGLIFT_EDIT_LABELS") {
            let dark = colorScheme == .dark
            DebugLaunch.after(3) {
                if debugEnvFlag("AGLIFT_EDIT_LABELS") {
                    Task { await showLabelPicker(dark) }
                } else {
                    Task { await showCategoryPicker(dark) }
                }
            }
            if !debugEnvFlag("AGLIFT_EDIT_HOLD") {
                DebugLaunch.after(6) { Presenter.debugPopTop() }
            }
        }
        if debugEnvFlag("AGLIFT_EDIT_MEMBERS") {
            DebugLaunch.after(3) { toggleMemberSearch() }
        }
        if let picker = DebugLaunch.consume("AGLIFT_EDIT_DATE"), picker == "date" || picker == "time" {
            DebugLaunch.after(3) {
                Task {
                    if picker == "time" {
                        await pickTime(true)
                    } else {
                        await pickDate(true)
                    }
                }
            }
        }
        #endif
        Task {
            await provider.fetchCategories()
            tryPreselectCategory()
        }
        Task { await provider.fetchLabels() }
        Task { await provider.fetchEditTaskUsers(task.id, projectId: task.projectId) }
    }

    private func onSearchingUsersChanged(_ prev: Bool, _ now: Bool) {
        if !mounted { return }
        if prev && !now && showMemberSearch {
            scrollToBottomAfterFrame()
        }
    }

    private func scrollToBottomAfterFrame() {
        Task { @MainActor in
            await Task.yield()
            scrollToBottom()
        }
    }

    private func scrollToBottom() {
        guard let scrollProxy else { return }
        withAnimation(.flutterEaseOut(0.25)) {
            scrollProxy.scrollTo(EditTaskSheetView.bottomAnchor, anchor: .bottom)
        }
    }

    private func tryPreselectCategory() {
        if categoryPreselected || categoryId != nil || !mounted { return }
        guard let name = task.categoryName else { return }
        let match = provider.categories.first { $0.name.lowercased() == name.lowercased() }
        if let match {
            categoryId = match.id
            initialCategoryId = match.id
            categoryPreselected = true
        }
    }

    private var isDirty: Bool {
        let t = task
        let origLabels = Set(t.labels.map { $0.id })
        let labels = Set(labelIds)
        return headingText.trimmingCharacters(in: .whitespacesAndNewlines) != t.heading.trimmingCharacters(in: .whitespacesAndNewlines) ||
            descText.trimmingCharacters(in: .whitespacesAndNewlines) != htmlToPlainText(t.description).trimmingCharacters(in: .whitespacesAndNewlines) ||
            priority != t.priority ||
            isScheduleDirty ||
            categoryId != initialCategoryId ||
            origLabels.count != labels.count ||
            !origLabels.isSuperset(of: labels) ||
            !membersToRemove.isEmpty ||
            !membersToAdd.isEmpty
    }

    private func confirmDiscard() async {
        if isSaving { return }
        if !isDirty {
            modal?.pop(false)
            return
        }
        let discard = await Presenter.showDialog {
            EditTaskDiscardDialog()
        } as? Bool
        if discard == true && mounted { modal?.pop(false) }
    }

    private func save() async {
        let heading = headingText.trimmingCharacters(in: .whitespacesAndNewlines)
        if heading.isEmpty {
            errorMsg = L10n.editTaskTitleEmpty
            return
        }
        let scheduleDirty = isScheduleDirty
        let timesDirty = startTime != EditTaskSheetView.origStartTime(task) ||
            dueTime != EditTaskSheetView.origDueTime(task)
        if timesDirty, let s = startDate, let d = dueDate,
           s.year == d.year && s.month == d.month && s.day == d.day,
           dueTime.minutes <= startTime.minutes {
            errorMsg = L10n.taskDueTimeAfterStart
            return
        }
        isSaving = true
        errorMsg = nil

        var data: [String: Any?] = [
            "heading": heading,
            "description": editedHtml(task.description, descText.trimmingCharacters(in: .whitespacesAndNewlines)),
            "priority": priority,
        ]
        if let startDate { data["start_date"] = EditTaskSheetView.dateFmt.format(startDate) }
        if startDate != nil && scheduleDirty { data["start_time"] = startTime.hhmm }
        if let dueDate { data["due_date"] = EditTaskSheetView.dateFmt.format(dueDate) }
        if dueDate != nil && scheduleDirty { data["due_time"] = dueTime.hhmm }
        data.updateValue(categoryId, forKey: "task_category_id")

        let (ok, err) = await provider.updateTask(task.id, data)
        if !mounted { return }

        if !ok {
            isSaving = false
            errorMsg = err ?? L10n.editTaskSaveFailed
            return
        }

        var failure: String?

        let origIds = Set(task.labels.map { $0.id })
        let currentIds = Set(labelIds)
        if !origIds.subtracting(currentIds).isEmpty || !currentIds.subtracting(origIds).isEmpty {
            let ok = await provider.syncTaskLabels(task.id, labelIds)
            if !mounted { return }
            if !ok && failure == nil { failure = provider.actionError ?? L10n.editTaskSaveFailed }
        }

        for uid in membersToRemove {
            let ok = await provider.removeTaskMember(task.id, uid)
            if !mounted { return }
            if !ok && failure == nil { failure = provider.actionError ?? L10n.editTaskSaveFailed }
        }

        if !membersToAdd.isEmpty {
            let ok = await provider.addTaskMembers(task.id, membersToAdd.map { $0.id })
            if !mounted { return }
            if !ok && failure == nil { failure = provider.actionError ?? L10n.editTaskSaveFailed }
        }

        await provider.fetchTaskDetail(task.id)
        if !mounted { return }

        if let failure {
            Fluttertoast.showToast(
                msg: failure,
                backgroundColor: AppColors.errorStrong,
                textColor: Colors.white
            )
        } else {
            Fluttertoast.showToast(msg: L10n.editTaskSaveSuccess)
        }
        modal?.pop(true)
    }

    private func pickDate(_ isStart: Bool) async {
        let now = DateTime.now()
        let initial = isStart ? (startDate ?? now) : (dueDate ?? startDate ?? now)
        let first = isStart
            ? now.subtract(Duration(days: 365 * 2))
            : (startDate ?? now.subtract(Duration(days: 365 * 2)))

        let result = await Presenter.showDialog {
            EditTaskDatePickerDialog(
                initialDate: initial.isBefore(first) ? first : initial,
                firstDate: first,
                lastDate: DateTime(now.year + 5)
            )
        }
        guard let picked = result as? DateTime, mounted else { return }
        if isStart {
            startDate = picked
            if let due = dueDate, due.isBefore(picked) { dueDate = picked }
        } else {
            dueDate = picked
        }
    }

    private func pickTime(_ isStart: Bool) async {
        let result = await Presenter.showDialog {
            EditTaskTimePickerDialog(
                title: isStart ? L10n.taskStartTimeLabel : L10n.taskDueTimeLabel,
                initialTime: isStart ? startTime : dueTime
            )
        }
        guard let picked = result as? EditSheetTimeOfDay, mounted else { return }
        if isStart {
            startTime = picked
        } else {
            dueTime = picked
        }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let glass = AppGlass.of(colorScheme)

        GlassSurface(borderRadius: .vertical(top: 24), fill: glass.sheet, blur: 30, elevated: false) {
            VStack(spacing: 0) {
                EditSheetHandle(isDark: isDark)
                EditSheetHeader(
                    isSaving: isSaving,
                    onCancel: isSaving ? nil : { Task { await confirmDiscard() } },
                    onSave: isSaving ? nil : { Task { await save() } },
                    isDark: isDark
                )
                FDivider(height: 1, color: glass.sep)
                if let errorMsg {
                    EditSheetErrorBanner(message: errorMsg)
                }
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            listContent(isDark)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(EdgeInsets.fromLTRB(16, 20, 16, viewInsetsBottom + safeBottom + 32))
                            Color.clear.frame(height: 0).id(EditTaskSheetView.bottomAnchor)
                        }
                    }
                    .scrollDismissesKeyboard(.never)
                    .onAppear { scrollProxy = proxy }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity)
            .frame(height: screenSize.height * sheetSize, alignment: .top)
        }
        .onAppear { onAppearFetch() }
        .onChange(of: provider.isSearchingUsers) { old, new in
            onSearchingUsersChanged(old, new)
        }
        .modifier(SheetTapAbsorber(height: screenSize.height))
    }

    @ViewBuilder
    private func listContent(_ isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleSection(isDark)
            Spacer().frame(height: 16)
            prioritySection(isDark)
            Spacer().frame(height: 16)
            datesSection(isDark)
            Spacer().frame(height: 16)
            descSection(isDark)
            Spacer().frame(height: 16)
            categorySection(isDark)
            Spacer().frame(height: 16)
            if perm.can(AppPermissions.taskLabels) {
                VStack(alignment: .leading, spacing: 0) {
                    labelsSection(isDark)
                    Spacer().frame(height: 16)
                }
            }
            memberSection(isDark)
        }
    }

    private func titleSection(_ isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            EditSheetLabel(L10n.editTaskTitleSection, isDark)
            Spacer().frame(height: 6)
            EditSheetInputBox(isDark: isDark) {
                InputField(
                    text: $headingText,
                    decoration: InputDecoration(
                        hintText: L10n.editTaskTitleHint,
                        hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                        fillColor: Colors.transparent,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        enabledBorder: InputBorder.none
                    ),
                    style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                    textCapitalization: .sentences,
                    autofocus: debugEnvFlag("AGLIFT_EDIT_FOCUS")
                )
            }
        }
    }

    private func prioritySection(_ isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            EditSheetLabel(L10n.editTaskPriority, isDark)
            Spacer().frame(height: 8)
            HStack(spacing: 0) {
                ForEach(["low", "medium", "high"], id: \.self) { p in
                    let isActive = priority == p
                    let color = PriorityUtils.colorOf(p)
                    let glass = AppGlass.of(colorScheme)
                    let borderWidth: CGFloat = isActive ? 1.5 : 1
                    VStack(spacing: 0) {
                        Icon(PriorityUtils.iconOf(p), size: 16, color: isActive ? glass.chipInk(color) : AppGlass.of(colorScheme).ink2)
                        Spacer().frame(height: 4)
                        Text(PriorityUtils.labelOf(p))
                            .style(TextStyle(
                                fontSize: AppFontSize.caption,
                                fontWeight: isActive ? .w700 : .w500,
                                color: isActive ? glass.chipInk(color) : glass.ink2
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
                                    : glass.inset)
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(
                                    isActive ? color.withValues(alpha: 0.5) : glass.sep,
                                    lineWidth: borderWidth
                                )
                        }
                        .animation(.linear(duration: 0.18), value: isActive)
                    )
                    .contentShape(Rectangle())
                    .pressable(haptic: .selection) { priority = p }
                    .padding(.trailing, p != "high" ? 8 : 0)
                }
            }
        }
    }

    private func datesSection(_ isDark: Bool) -> some View {
        let df = DateFormat("d MMM yyyy", AppDateFormatter.localeTag)
        return VStack(alignment: .leading, spacing: 0) {
            EditSheetLabel(L10n.editTaskSchedule, isDark)
            Spacer().frame(height: 8)
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    EditSheetDateCard(
                        label: L10n.taskStart,
                        value: startDate,
                        isDark: isDark,
                        formatter: df,
                        onTap: { Task { await pickDate(true) } }
                    )
                    Spacer().frame(height: 8)
                    EditSheetTimeCard(
                        label: L10n.taskStartTimeLabel,
                        text: startTime.hhmm,
                        isDark: isDark,
                        onTap: { Task { await pickTime(true) } }
                    )
                }
                .frame(maxWidth: .infinity)
                Icon(Icons.arrow_forward_rounded, size: 16, color: AppGlass.of(colorScheme).ink2)
                    .padding(.horizontal, 10)
                VStack(spacing: 0) {
                    EditSheetDateCard(
                        label: L10n.subTaskDateDue,
                        value: dueDate,
                        isDark: isDark,
                        formatter: df,
                        onTap: { Task { await pickDate(false) } }
                    )
                    Spacer().frame(height: 8)
                    EditSheetTimeCard(
                        label: L10n.taskDueTimeLabel,
                        text: dueTime.hhmm,
                        isDark: isDark,
                        onTap: { Task { await pickTime(false) } }
                    )
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func descSection(_ isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            EditSheetLabel(L10n.taskDescription, isDark)
            Spacer().frame(height: 6)
            EditSheetInputBox(isDark: isDark) {
                InputField(
                    text: $descText,
                    decoration: InputDecoration(
                        hintText: L10n.editTaskDescHint,
                        hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                        fillColor: Colors.transparent,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        enabledBorder: InputBorder.none
                    ),
                    style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                    textCapitalization: .sentences,
                    maxLines: 4,
                    minLines: 2
                )
            }
        }
    }

    private func categorySection(_ isDark: Bool) -> some View {
        let cats = provider.categories
        let selName = cats.first { $0.id == categoryId }?.name
        return VStack(alignment: .leading, spacing: 0) {
            EditSheetLabel(L10n.editTaskCategory, isDark)
            Spacer().frame(height: 6)
            EditSheetInputBox(isDark: isDark) {
                HStack(spacing: 0) {
                    Icon(Icons.label_outline_rounded, size: 16,
                         color: selName != nil
                            ? AppGlass.of(colorScheme).accentInk(AppColors.primary)
                            : AppGlass.of(colorScheme).ink2)
                    Spacer().frame(width: 8)
                    Text(selName ?? L10n.editTaskCategoryHint)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            color: selName != nil
                                ? (isDark ? Colors.white : AppColors.textPrimary)
                                : AppGlass.of(colorScheme).ink2
                        ))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if selName != nil {
                        Icon(Icons.close_rounded, size: 16, color: AppGlass.of(colorScheme).ink2)
                            .padding(.leading, 8)
                            .tapZone(AppTouch.min) { categoryId = nil }
                    } else {
                        Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppGlass.of(colorScheme).ink2)
                    }
                }
                .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
            }
            .contentShape(Rectangle())
            .pressable { Task { await showCategoryPicker(isDark) } }
        }
    }

    private func showCategoryPicker(_ isDark: Bool) async {
        let bg = AppGlass.of(colorScheme).sheet
        let categories = provider.categories
        let selectedId = categoryId
        let picked = await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            topRadius: 0
        ) {
            CategoryPickerSheet(categories: categories, selectedId: selectedId, isDark: isDark, bg: bg)
        } as? Int
        if !mounted { return }
        categoryId = picked == -1 ? nil : (picked ?? categoryId)
    }

    private func labelsSection(_ isDark: Bool) -> some View {
        let allLabels = provider.labels
        let selectedLabels = allLabels.filter { labelIds.contains($0.id) }

        return VStack(alignment: .leading, spacing: 0) {
            EditSheetLabel(L10n.taskLabel, isDark)
            Spacer().frame(height: 8)

            if !selectedLabels.isEmpty {
                Wrap(spacing: 8, runSpacing: 8) {
                    ForEach(selectedLabels) { lbl in
                        let color = editSheetParseColor(lbl.color)
                        let ink = AppGlass.of(colorScheme).chipInk(color)
                        HStack(spacing: 0) {
                            Circle().fill(color).frame(width: 8, height: 8)
                            Spacer().frame(width: 6)
                            Text(lbl.labelName)
                                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: ink))
                            Spacer().frame(width: 6)
                            Icon(Icons.close_rounded, size: 13, color: ink.withValues(alpha: 0.7))
                                .tapZone {
                                    if let i = labelIds.firstIndex(of: lbl.id) { labelIds.remove(at: i) }
                                }
                        }
                        .padding(EdgeInsets.fromLTRB(8, 4, 6, 4))
                        .padding(1.5)
                        .background(RoundedRectangle(cornerRadius: 20).fill(color.withValues(alpha: 0.12)))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(color.withValues(alpha: 0.45), lineWidth: 1.5))
                    }
                }
                Spacer().frame(height: 8)
            }

            if provider.isLoadingLabels {
                EditSheetLoadingRow()
            } else if allLabels.isEmpty {
                Text(L10n.editTaskNoLabel)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
            } else {
                EditSheetInputBox(isDark: isDark) {
                    HStack(spacing: 0) {
                        Icon(Icons.sell_outlined, size: 16,
                             color: !selectedLabels.isEmpty
                                ? AppGlass.of(colorScheme).accentInk(AppColors.primary)
                                : AppGlass.of(colorScheme).ink2)
                        Spacer().frame(width: 8)
                        Text(selectedLabels.isEmpty ? L10n.editTaskLabelHint : L10n.editTaskLabelAddMore)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                color: !selectedLabels.isEmpty
                                    ? AppGlass.of(colorScheme).ink2
                                    : AppGlass.of(colorScheme).ink2
                            ))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppGlass.of(colorScheme).ink2)
                    }
                    .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
                }
                .contentShape(Rectangle())
                .pressable { Task { await showLabelPicker(isDark) } }
            }
        }
    }

    private func showLabelPicker(_ isDark: Bool) async {
        let bg = AppGlass.of(colorScheme).sheet
        let labels = provider.labels
        let selected = labelIds
        let result = await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            topRadius: 0
        ) {
            LabelPickerSheet(labels: labels, selectedIds: selected, isDark: isDark, bg: bg)
        } as? [Int]
        guard mounted, let result else { return }
        labelIds = result
    }

    private func toggleMemberSearch() {
        let willShow = !showMemberSearch
        showMemberSearch = willShow
        if !willShow {
            memberQuery = ""
            memberQueryText = ""
        }
        Task { @MainActor in
            await Task.yield()
            if !mounted { return }
            if willShow {
                if sheetSize < 0.94 {
                    withAnimation(.flutterEaseOut(0.3)) { sheetSize = 0.95 }
                    try? await Task.sleep(for: .milliseconds(300))
                }
                scrollToBottom()
            } else {
                if sheetSize > 0.91 {
                    withAnimation(.flutterEaseOut(0.25)) { sheetSize = 0.9 }
                }
            }
        }
    }

    private func memberSection(_ isDark: Bool) -> some View {
        var effectiveMembers = displayMembers.filter { !membersToRemove.contains($0.id) }
        effectiveMembers.append(contentsOf: membersToAdd)
        let available = provider.userSearchResults
            .filter { u in !effectiveMembers.contains { $0.id == u.id } }
            .filter { u in memberQuery.isEmpty || u.name.lowercased().contains(memberQuery.lowercased()) }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                EditSheetLabel(L10n.editTaskMembers, isDark)
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    Icon(showMemberSearch ? Icons.close_rounded : Icons.person_add_outlined,
                         size: 13,
                         color: showMemberSearch
                            ? AppGlass.of(colorScheme).sheetChipInk(AppColors.primary)
                            : AppGlass.of(colorScheme).ink2)
                    Spacer().frame(width: 4)
                    Text(showMemberSearch ? L10n.editTaskMembersClose : L10n.editTaskMembersAdd)
                        .style(TextStyle(
                            fontSize: AppFontSize.caption,
                            fontWeight: .w600,
                            color: showMemberSearch
                                ? AppGlass.of(colorScheme).sheetChipInk(AppColors.primary)
                                : AppGlass.of(colorScheme).ink2
                        ))
                }
                .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
                .padding(1)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(showMemberSearch ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent)
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(
                                showMemberSearch ? AppColors.primary.withValues(alpha: 0.4)
                                    : AppGlass.of(colorScheme).sep,
                                lineWidth: 1
                            )
                    }
                    .animation(.linear(duration: 0.15), value: showMemberSearch)
                )
                .contentShape(Rectangle())
                .pressable { toggleMemberSearch() }
            }
            Spacer().frame(height: 10)

            if effectiveMembers.isEmpty && !showMemberSearch {
                Text(L10n.editTaskNoMember)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
            } else {
                Wrap(spacing: 8, runSpacing: 8) {
                    ForEach(effectiveMembers, id: \.id) { m in
                        let isNew = membersToAdd.contains { $0.id == m.id }
                        EditSheetMemberChip(
                            member: m,
                            isDark: isDark,
                            isNew: isNew,
                            onRemove: {
                                if isNew {
                                    membersToAdd.removeAll { $0.id == m.id }
                                } else if !membersToRemove.contains(m.id) {
                                    membersToRemove.append(m.id)
                                }
                            }
                        )
                    }
                }
            }

            if showMemberSearch {
                Spacer().frame(height: 12)
                EditSheetInputBox(isDark: isDark) {
                    InputField(
                        text: $memberQueryText,
                        decoration: InputDecoration(
                            hintText: L10n.editTaskMembersSearch,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                            prefixIcon: AnyView(Icon(Icons.search_rounded, size: 16, color: AppGlass.of(colorScheme).ink2)),
                            fillColor: Colors.transparent,
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            enabledBorder: InputBorder.none,
                            isDense: true
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        autofocus: true,
                        onChanged: { v in
                            memberQuery = v
                            scrollToBottomAfterFrame()
                        }
                    )
                }
                Spacer().frame(height: 6)
                if provider.isSearchingUsers {
                    EditSheetLoadingRow()
                        .padding(EdgeInsets.all(12))
                } else if available.isEmpty {
                    Text(memberQuery.isEmpty ? L10n.editTaskMembersAllAdded : L10n.editTaskMembersUserNotFound)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 12)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(available.enumerated()), id: \.element.id) { i, u in
                                if i > 0 {
                                    FDivider(height: 1, color: AppGlass.of(colorScheme).sep)
                                }
                                InkWell(radius: 8, onTap: {
                                    membersToAdd.append(u)
                                    memberQuery = ""
                                    memberQueryText = ""
                                    showMemberSearch = false
                                }) {
                                    HStack(spacing: 0) {
                                        EditSheetInitialAvatar(name: u.name, size: 30)
                                        Spacer().frame(width: 10)
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(u.name)
                                                .style(TextStyle(
                                                    fontSize: AppFontSize.body,
                                                    fontWeight: .w500,
                                                    color: isDark ? Colors.white : AppColors.textPrimary
                                                ))
                                            if let email = u.email {
                                                Text(email)
                                                    .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(colorScheme).ink2))
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        Icon(Icons.add_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                                    }
                                    .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
                                }
                            }
                        }
                        .padding(.bottom, safeBottom)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { memberListHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(memberListHeight, 198))
                    .frame(maxWidth: .infinity)
                    .padding(1)
                    .insetDecoration(AppGlass.of(colorScheme), radius: 12)
                }
            }
        }
    }
}

private func editSheetParseColor(_ hex: String) -> Color {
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

private struct CategoryPickerSheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    let categories: [TaskCategoryModel]
    let selectedId: Int?
    let isDark: Bool
    let bg: Color

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""
    @State private var ctrlText = ""
    @State private var listHeight: CGFloat = 0

    private var filtered: [TaskCategoryModel] {
        query.isEmpty
            ? categories
            : categories.filter { $0.name.lowercased().contains(query.lowercased()) }
    }

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        let border = glass.sep
        GlassSurface(
            padding: EdgeInsets.fromLTRB(16, 16, 16, viewInsetsBottom + 24),
            borderRadius: .vertical(top: 20),
            fill: bg,
            blur: 30,
            elevated: false
        ) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isDark ? Colors.white12 : AppColors.grey300)
                    .frame(width: 36, height: 4)
                Spacer().frame(height: 16)
                InputField(
                    text: $ctrlText,
                    decoration: InputDecoration(
                        hintText: L10n.editTaskCategorySearch,
                        hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                        prefixIcon: AnyView(Icon(Icons.search_rounded, size: 16, color: AppGlass.of(colorScheme).ink2)),
                        filled: true,
                        fillColor: glass.inset,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                        enabledBorder: .outline(radius: 12, color: border, width: 1),
                        isDense: true
                    ),
                    style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                    autofocus: true,
                    onChanged: { v in query = v }
                )
                Spacer().frame(height: 8)
                ScrollView {
                    VStack(spacing: 0) {
                        catTile(nil, L10n.editTaskCategoryNone, true, border)
                        ForEach(filtered) { c in
                            catTile(c.id, c.name, false, border)
                        }
                        if filtered.isEmpty && !query.isEmpty {
                            Text(L10n.editTaskCategoryNotFound)
                                .style(TextStyle(fontSize: AppFontSize.small, color: glass.ink2))
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(EdgeInsets.all(16))
                        }
                    }
                    .padding(.bottom, safeBottom)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(listHeight, 320))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func catTile(_ id: Int?, _ label: String, _ isNone: Bool, _ border: Color) -> some View {
        let isSelected = id == selectedId
        let accent = AppGlass.of(colorScheme).sheetAccentInk(AppColors.primary)
        return InkWell(radius: 8, onTap: { modal?.pop(id ?? -1) }) {
            HStack(spacing: 0) {
                Icon(isNone ? Icons.remove_circle_outline_rounded : Icons.label_rounded,
                     size: 15,
                     color: isSelected ? accent : AppGlass.of(colorScheme).ink2)
                Spacer().frame(width: 10)
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isSelected ? .w600 : .w400,
                        color: isSelected ? accent
                            : (isDark ? Colors.white : AppColors.textPrimary)
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Icon(Icons.check_rounded, size: 16, color: accent)
                }
            }
            .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 10))
        }
    }
}

private struct LabelPickerSheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    let labels: [LabelModel]
    let isDark: Bool
    let bg: Color

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var selected: [Int]
    @State private var query = ""
    @State private var ctrlText = ""
    @State private var listHeight: CGFloat = 0

    init(labels: [LabelModel], selectedIds: [Int], isDark: Bool, bg: Color) {
        self.labels = labels
        self.isDark = isDark
        self.bg = bg
        _selected = State(initialValue: selectedIds)
    }

    private var filtered: [LabelModel] {
        query.isEmpty
            ? labels
            : labels.filter { $0.labelName.lowercased().contains(query.lowercased()) }
    }

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        GlassSurface(
            padding: EdgeInsets.fromLTRB(16, 16, 16, viewInsetsBottom + 24),
            borderRadius: .vertical(top: 20),
            fill: bg,
            blur: 30,
            elevated: false
        ) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isDark ? Colors.white12 : AppColors.grey300)
                    .frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity)
                // Jarak 6 + 6 di sini, bukan 12 + 12: sasaran ketuk tombol Selesai 48 (rupa
                // tetap 36), 6 di atas dan di bawahnya mengisi sisanya.
                Spacer().frame(height: 6)
                HStack(spacing: 0) {
                    Text(L10n.editTaskLabelTitle)
                        .style(TextStyle(
                            fontSize: AppFontSize.title,
                            fontWeight: .w700,
                            color: isDark ? Colors.white : AppColors.textPrimary
                        ))
                    Spacer(minLength: 0)
                    EditSheetFilledButton(
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        radius: 8,
                        onPressed: { modal?.pop(selected) }
                    ) {
                        Text(L10n.done)
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
                    }
                }
                Spacer().frame(height: 6)
                InputField(
                    text: $ctrlText,
                    decoration: InputDecoration(
                        hintText: L10n.editTaskLabelSearch,
                        hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                        prefixIcon: AnyView(Icon(Icons.search_rounded, size: 16, color: AppGlass.of(colorScheme).ink2)),
                        filled: true,
                        fillColor: glass.inset,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                        enabledBorder: .outline(radius: 12, color: glass.sep, width: 1),
                        isDense: true
                    ),
                    style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                    autofocus: false,
                    onChanged: { v in query = v }
                )
                Spacer().frame(height: 8)
                if filtered.isEmpty {
                    Text(L10n.editTaskLabelNotFound)
                        .style(TextStyle(fontSize: AppFontSize.small, color: glass.ink2))
                        .multilineTextAlignment(.center)
                        .padding(EdgeInsets.all(24))
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { i, lbl in
                                if i > 0 {
                                    FDivider(height: 1, color: glass.sep)
                                }
                                labelTile(lbl)
                            }
                        }
                        .padding(.bottom, safeBottom)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(listHeight, 360))
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func labelTile(_ lbl: LabelModel) -> some View {
        let color = editSheetParseColor(lbl.color)
        let isSelected = selected.contains(lbl.id)
        return InkWell(radius: 8, onTap: {
            if isSelected {
                if let i = selected.firstIndex(of: lbl.id) { selected.remove(at: i) }
            } else {
                selected.append(lbl.id)
            }
        }) {
            HStack(spacing: 0) {
                Circle()
                    .fill(color)
                    .boxShadow(color: color.withValues(alpha: 0.4), blurRadius: 4, offset: CGSize(width: 0, height: 1))
                    .frame(width: 12, height: 12)
                Spacer().frame(width: 12)
                Text(lbl.labelName)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isSelected ? .w600 : .w400,
                        color: isSelected
                            ? AppGlass.of(colorScheme).accentInk(color)
                            : (isDark ? Colors.white : AppColors.textPrimary)
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isSelected ? color : Colors.transparent)
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(
                                isSelected ? color : (isDark ? Colors.white.withValues(alpha: 0.2) : AppColors.grey300),
                                lineWidth: isSelected ? 0 : 1.5
                            )
                    }
                    .animation(.linear(duration: 0.15), value: isSelected)
                    if isSelected {
                        Icon(Icons.check_rounded, size: 13, color: Colors.white)
                    }
                }
                .frame(width: 20, height: 20)
            }
            .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 10))
        }
    }
}

private struct EditTaskDatePickerDialog: View {
    let firstDate: DateTime
    let lastDate: DateTime

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var selected: Date

    init(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) {
        let first = DateTime(firstDate.year, firstDate.month, firstDate.day)
        let last = DateTime(lastDate.year, lastDate.month, lastDate.day)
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
        let scheme = MaterialScheme.of(colorScheme)
        let isId = L10n.languageCode == "id"
        DialogShell(
            backgroundColor: scheme.surfaceContainerHigh,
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
                        .style(TextStyle.labelLarge.copyWith(color: scheme.onSurfaceVariant))
                    Spacer(minLength: 0)
                    Text(headline)
                        .style(TextStyle(fontSize: 32, fontWeight: .w400, fontFamily: .w400, color: scheme.onSurfaceVariant, letterSpacing: 0, height: 1.25))
                        .lineLimit(1)
                    Spacer().frame(height: 12)
                }
                .padding(.leading, 24)
                .padding(.trailing, 12)
                .frame(height: 120, alignment: .topLeading)
                FDivider(height: 1, color: scheme.outlineVariant)
                DatePicker("", selection: $selected, in: firstDate.date...lastDate.date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(colorScheme == .dark ? AppColors.primaryLight : AppColors.primary)
                    .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    TextButtonView(onPressed: { modal?.pop(nil) }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    TextButtonView(onPressed: {
                        let dt = DateTime(date: selected)
                        modal?.pop(DateTime(dt.year, dt.month, dt.day))
                    }) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets.fromLTRB(12, 0, 12, 12))
            }
        }
    }
}

private struct EditTaskTimePickerDialog: View {
    let title: String

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var selection: Date

    init(title: String, initialTime: EditSheetTimeOfDay) {
        self.title = title
        let now = DateTime.now()
        _selection = State(initialValue: DateTime(now.year, now.month, now.day, initialTime.hour, initialTime.minute).date)
    }

    private func confirm() {
        let c = DateTime.localCalendar.dateComponents([.hour, .minute], from: selection)
        modal?.pop(EditSheetTimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0))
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

private struct EditSheetFilledButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color = AppColors.primary
    var foregroundColor: Color? = nil
    /// Latar saat nonaktif; nil = abu bawaan Material (onSurface 12%).
    var disabledBackgroundColor: Color? = nil
    var padding: EdgeInsets
    var radius: CGFloat
    var onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let fg = enabled ? (foregroundColor ?? scheme.onPrimary) : scheme.onSurface.withValues(alpha: 0.38)
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
                .iconTheme(color: fg, size: 18)
                .padding(padding)
        }
        .buttonStyle(EditSheetFilledStyle(
            fill: enabled ? backgroundColor : disabledBackgroundColor ?? scheme.onSurface.withValues(alpha: 0.12),
            pressedColor: fg,
            radius: radius
        ))
        .disabled(!enabled)
    }
}

/// Badan tombol (latar + redup saat ditekan) tetap seukuran isinya; sasaran ketuknya minimal
/// `AppTouch.min` di tiap sisi, berpusat di badan itu (di Flutter: `tapTargetSize: padded`).
private struct EditSheetFilledStyle: ButtonStyle {
    let fill: Color
    let pressedColor: Color
    let radius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(RoundedRectangle(cornerRadius: radius).fill(fill))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .fill(pressedColor.opacity(configuration.isPressed ? 0.1 : 0))
                    .allowsHitTesting(false)
            )
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .frame(minWidth: AppTouch.min, minHeight: AppTouch.min)
            .contentShape(Rectangle())
    }
}

private struct EditSheetHandle: View {
    let isDark: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300)
            .frame(width: 40, height: 4)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity)
    }
}

private struct EditSheetHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let isSaving: Bool
    let onCancel: (() -> Void)?
    let onSave: (() -> Void)?
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            TextButtonView(onPressed: onCancel) {
                Text(L10n.cancel)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: AppGlass.of(colorScheme).ink2
                    ))
            }
            .frame(minWidth: 64, minHeight: 48)
            Text(L10n.editTaskSheetTitle)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            EditSheetFilledButton(
                foregroundColor: Colors.white,
                // Nonaktif hanya selama menyimpan: latar tetap biru (redup) supaya pemutar
                // putihnya terlihat, sama dengan tombol Simpan lembar lain.
                disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.6),
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                radius: 10,
                onPressed: onSave
            ) {
                if isSaving {
                    CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 16)
                } else {
                    Text(L10n.save)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
                }
            }
        }
        .padding(EdgeInsets.fromLTRB(8, 4, 16, 8))
    }
}

private struct EditTaskDiscardDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AlertDialogView(radius: 16) {
            Text(L10n.editTaskDiscardConfirm)
                .style(TextStyle(fontWeight: .w700))
        } content: {
            Text(L10n.editTaskDiscardBody).style(nil)
        } actions: {
            TextButtonView(onPressed: { modal?.pop(false) }) {
                Text(L10n.keepEditing).style(nil)
            }
            .frame(minHeight: 48)
            TextButtonView(foregroundColor: AppGlass.of(colorScheme).textInk(AppColors.error), onPressed: { modal?.pop(true) }) {
                Text(L10n.discardChanges).style(nil)
            }
            .frame(minHeight: 48)
        }
    }
}

private struct EditSheetErrorBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String

    var body: some View {
        HStack(spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 15, color: AppGlass.of(colorScheme).chipInk(AppColors.error))
            Spacer().frame(width: 8)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).chipInk(AppColors.error)))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 10))
        .padding(1)
        .background(RoundedRectangle(cornerRadius: 10).fill(AppColors.error.withValues(alpha: 0.1)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(AppColors.error.withValues(alpha: 0.3), lineWidth: 1))
        .padding(EdgeInsets.fromLTRB(16, 0, 16, 4))
    }
}

private struct EditSheetLabel: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String
    let isDark: Bool

    init(_ text: String, _ isDark: Bool) {
        self.text = text
        self.isDark = isDark
    }

    var body: some View {
        Text(text)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: .w600,
                color: AppGlass.of(colorScheme).ink2
            ))
    }
}

private struct EditSheetInputBox<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let isDark: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(1)
            .insetDecoration(AppGlass.of(colorScheme), radius: 12)
    }
}

private struct EditSheetDateCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let value: DateTime?
    let isDark: Bool
    let formatter: DateFormat
    let onTap: () -> Void

    var body: some View {
        let hasValue = value != nil
        let glass = AppGlass.of(colorScheme)
        let ink = glass.sheetChipInk(AppColors.primary)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w600,
                        color: hasValue ? ink : glass.ink2
                    ))
                Spacer(minLength: 0)
                Spacer().frame(height: 12)
            }
            Spacer().frame(height: 4)
            HStack(spacing: 0) {
                Icon(Icons.calendar_today_rounded, size: 12,
                     color: hasValue ? ink : AppGlass.of(colorScheme).ink2)
                Spacer().frame(width: 4)
                Text(value.map { formatter.format($0) } ?? L10n.projectPickDate)
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        fontWeight: hasValue ? .w600 : .w400,
                        color: hasValue
                            ? (isDark ? Colors.white : AppColors.textPrimary)
                            : AppGlass.of(colorScheme).ink2
                    ))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(EdgeInsets.all(10))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(hasValue
                    ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06)
                    : glass.inset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    hasValue ? AppColors.primary.withValues(alpha: 0.4) : glass.sep,
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .pressable { onTap() }
    }
}

private struct EditSheetTimeCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let text: String
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Icon(Icons.access_time_rounded, size: 12, color: AppGlass.of(colorScheme).sheetChipInk(AppColors.primary))
            Spacer().frame(width: 4)
            Text(text)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
        }
        .padding(.horizontal, 10)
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

private struct EditSheetMemberChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let member: TaskMemberModel
    let isDark: Bool
    let isNew: Bool
    let onRemove: () -> Void

    var body: some View {
        let bgColor = isNew
            ? AppColors.success.withValues(alpha: 0.12)
            : AppGlass.of(colorScheme).inset
        let borderColor = isNew
            ? AppColors.success.withValues(alpha: 0.4)
            : AppGlass.of(colorScheme).sep

        HStack(spacing: 0) {
            EditSheetInitialAvatar(name: member.name, size: 22)
            Spacer().frame(width: 6)
            Text(member.name.components(separatedBy: " ").first ?? "")
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w500,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
            Spacer().frame(width: 6)
            Icon(Icons.close_rounded, size: 13, color: AppGlass.of(colorScheme).ink2)
                .tapZone { onRemove() }
        }
        .padding(EdgeInsets.fromLTRB(4, 4, 8, 4))
        .padding(1)
        .background(RoundedRectangle(cornerRadius: 20).fill(bgColor))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(borderColor, lineWidth: 1))
    }
}

private struct EditSheetInitialAvatar: View {
    let name: String
    let size: CGFloat

    var body: some View {
        let initial = name.isEmpty ? "?" : String(name.prefix(1)).uppercased()
        ZStack {
            Circle()
                .fill(LinearGradient(
                    colors: [AppColors.primaryLight, AppColors.primaryDark],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            Text(initial)
                .style(TextStyle(
                    fontSize: size * 0.4,
                    fontWeight: .w700,
                    color: Colors.white
                ))
        }
        .frame(width: size, height: size)
    }
}

private struct EditSheetLoadingRow: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 0) {
            CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 14)
            Spacer().frame(width: 10)
            Text(L10n.loading)
                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
            Spacer(minLength: 0)
        }
    }
}
