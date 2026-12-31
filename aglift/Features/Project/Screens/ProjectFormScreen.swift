import SwiftUI
import UIKit

private struct StepMeta {
    let icon: IconData
    var skippable = false
}

private let kSteps: [StepMeta] = [
    StepMeta(icon: Icons.edit_note_rounded),
    StepMeta(icon: Icons.account_balance_wallet_rounded, skippable: true),
    StepMeta(icon: Icons.people_alt_rounded, skippable: true),
]

private struct FormTimeOfDay: Equatable {
    let hour: Int
    let minute: Int
}

struct ProjectFormScreen: View {
    @Environment(ProjectViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.colorScheme) private var colorScheme

    @State private var step = 0
    @State private var page = 0

    @State private var nameCtrl = ""
    @State private var codeCtrl = ""
    @State private var summaryCtrl = ""
    @State private var notesCtrl = ""
    @State private var startDate: DateTime? = nil
    @State private var startTime = FormTimeOfDay(hour: 9, minute: 0)
    @State private var deadline: DateTime? = nil
    @State private var withoutDeadline = false

    @State private var budgetCtrl = ""
    @State private var hoursCtrl = ""
    @State private var currencyCtrl = ""

    @State private var selectedMembers: [ProjectMemberModel] = []
    @State private var memberQuery = ""

    @State private var createdProjectId: Int? = nil
    @State private var isBusy = false
    @State private var errorMsg: String? = nil

    let existing: ProjectModel?

    init(existing: ProjectModel? = nil) {
        self.existing = existing
        guard let p = existing else { return }
        func plainNumber(_ v: Double) -> String { v == v.rounded() ? String(format: "%.0f", v) : String(v) }
        _createdProjectId = State(initialValue: p.id)
        _nameCtrl = State(initialValue: p.projectName)
        _codeCtrl = State(initialValue: p.projectShortCode ?? "")
        _summaryCtrl = State(initialValue: htmlToPlainText(p.projectSummary))
        _notesCtrl = State(initialValue: htmlToPlainText(p.notes))
        _startDate = State(initialValue: p.startDate)
        let time = (p.startTime ?? "").split(separator: ":")
        if time.count >= 2, let h = Int(time[0]), let m = Int(time[1]) {
            _startTime = State(initialValue: FormTimeOfDay(hour: h, minute: m))
        }
        _deadline = State(initialValue: p.deadline)
        _withoutDeadline = State(initialValue: p.deadline == nil)
        if let b = p.projectBudget { _budgetCtrl = State(initialValue: plainNumber(b)) }
        if let h = p.hoursAllocated { _hoursCtrl = State(initialValue: plainNumber(h)) }
        _currencyCtrl = State(initialValue: p.currencyCode ?? "")
    }

    private var isEdit: Bool { existing != nil }

    private static func parseAmount(_ text: String) -> Double? {
        var t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " ", with: "")
        if t.isEmpty { return nil }
        if t.contains(",") {
            t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if t.range(of: "^[0-9]{1,3}(\\.[0-9]{3})+$", options: .regularExpression) != nil {
            t = t.replacingOccurrences(of: ".", with: "")
        }
        return Double(t)
    }

    private func goToStep(_ newStep: Int) {
        step = newStep
        errorMsg = nil
        withAnimation(.easeInOutCubic(0.38)) {
            page = newStep
        }
    }

    private func goBack() {
        if step > 0 { goToStep(step - 1) }
    }

    private func nextFromInfo() {
        errorMsg = nil

        if nameCtrl.trimmed.isEmpty {
            errorMsg = L10n.projectNameRequired
            return
        }
        if startDate == nil {
            errorMsg = L10n.projectStartRequired
            return
        }
        if !withoutDeadline && deadline == nil {
            errorMsg = L10n.projectDeadlineRequired
            return
        }
        goToStep(1)
    }

    private func nextFromBudget() async {
        errorMsg = nil

        let budgetText = budgetCtrl.trimmed
        let hoursText = hoursCtrl.trimmed
        let budget = Self.parseAmount(budgetText)
        let hours = Self.parseAmount(hoursText)
        if budgetText.isNotEmpty && budget == nil {
            errorMsg = L10n.projectBudgetInvalid
            return
        }
        if hoursText.isNotEmpty && hours == nil {
            errorMsg = L10n.projectHoursInvalid
            return
        }

        isBusy = true

        let fmt = DateFormat("dd-MM-yyyy")
        let timeFmt = "\(String(format: "%02d", startTime.hour)):\(String(format: "%02d", startTime.minute)):00"

        var data: [String: Any?] = [
            "project_name": nameCtrl.trimmed,
            "start_date": fmt.format(startDate!),
            "start_time": timeFmt,
            "without_deadline": withoutDeadline ? 1 : 0,
        ]
        if let deadline { data["deadline"] = fmt.format(deadline) }
        if codeCtrl.trimmed.isNotEmpty { data["project_short_code"] = codeCtrl.trimmed }
        if isEdit || summaryCtrl.trimmed.isNotEmpty { data["project_summary"] = editedHtml(existing?.projectSummary, summaryCtrl.trimmed) }
        if isEdit || notesCtrl.trimmed.isNotEmpty { data["notes"] = editedHtml(existing?.notes, notesCtrl.trimmed) }
        if let budget { data["project_budget"] = budget }
        if let hours { data["hours_allocated"] = hours }
        if currencyCtrl.trimmed.isNotEmpty { data["currency_code"] = currencyCtrl.trimmed.uppercased() }

        let mounted = AppRouter.shared.mountedCheck()
        if let createdProjectId {
            let (ok, errMsg) = await provider.updateProject(createdProjectId, data)
            guard mounted() else { return }
            if !ok {
                isBusy = false
                errorMsg = errMsg ?? L10n.projectUpdateFailed
                return
            }
            isBusy = false
            goToStep(2)
            return
        }

        let (ok, projectId, errMsg) = await provider.createProject(data)
        guard mounted() else { return }

        guard ok, let projectId else {
            isBusy = false
            errorMsg = errMsg ?? L10n.projectCreateFailed
            return
        }

        createdProjectId = projectId
        await provider.fetchAvailableUsers(projectId)
        guard mounted() else { return }

        isBusy = false
        goToStep(2)
    }

    private func finish(skipMembers: Bool = false) async {
        if !skipMembers && selectedMembers.isNotEmpty, let createdProjectId {
            let mounted = AppRouter.shared.mountedCheck()
            isBusy = true
            let added = await provider.addMembers(createdProjectId, selectedMembers.map { $0.id })
            guard mounted() else { return }
            if !added {
                isBusy = false
                errorMsg = L10n.projectAddMembersFailed
                return
            }
            isBusy = false
        }

        if let existing {
            Task { await provider.fetchProjectDetail(existing.id) }
            Task { await provider.fetchProjects() }
        }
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
                    Text(isEdit ? L10n.projectUpdatedSuccess : L10n.projectCreatedSuccess).style(nil)
                }
            }
        )
    }

    private func onClose() async {
        if createdProjectId != nil && !isEdit {
            let mounted = AppRouter.shared.mountedCheck()
            let confirm = await Presenter.showDialog {
                ProjectCloseDialog()
            } as? Bool
            if confirm != true || !mounted() { return }
            AppRouter.shared.pop()
            return
        }
        AppRouter.shared.pop()
    }

    private func pickDate(_ isStart: Bool) async {
        let now = DateTime.now()
        let firstDate = isStart ? DateTime(2020) : (startDate ?? now)
        let initial = isStart
            ? (startDate ?? now)
            : (deadline ?? (startDate ?? now))

        let picked = await Presenter.showDialog {
            ProjectFormDatePickerDialog(
                initialDate: initial.isBefore(firstDate) ? firstDate : initial,
                firstDate: firstDate,
                lastDate: DateTime(2035)
            )
        } as? DateTime
        guard let picked else { return }
        if isStart {
            startDate = picked
            if let deadline, deadline.isBefore(picked) {
                self.deadline = nil
            }
        } else {
            deadline = picked
        }
    }

    private func pickTime() async {
        let picked = await Presenter.showDialog {
            ProjectFormTimePickerDialog(initialTime: startTime)
        } as? FormTimeOfDay
        if let picked { startTime = picked }
    }

    var body: some View {
        content
            .task {
                if let existing { await provider.fetchAvailableUsers(existing.id) }
            }
            #if DEBUG
            .onAppear {
                if let s = DebugLaunch.consumeInt("AGLIFT_FORM_STEP") {
                    DebugLaunch.after(3.0) { goToStep(s) }
                }
                if DebugLaunch.consume("AGLIFT_FORM_PICK") == "1" {
                    DebugLaunch.after(5.0) {
                        if let first = provider.availableUsers.first, selectedMembers.isEmpty { selectedMembers.append(first) }
                    }
                }
            }
            #endif
    }

    @ViewBuilder
    private var content: some View {
        let isDark = colorScheme == .dark

        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: {
                        Text(isEdit ? L10n.projectEdit : L10n.projectCreate)
                            .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                    },
                    leading: {
                        IconButtonView(
                            icon: Icons.close_rounded,
                            size: 22,
                            color: isDark ? Colors.white : AppColors.textPrimary,
                            onPressed: { Task { await onClose() } }
                        )
                    }
                )
            },
            body: {
                VStack(spacing: 0) {
                    LinearProgressIndicator(
                        value: Double(step + 1) / Double(kSteps.count),
                        color: AppColors.primary,
                        backgroundColor: isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200,
                        minHeight: 3,
                        borderRadius: 0
                    )
                    .frame(height: 3)

                    StepBar(currentStep: step, isDark: isDark)

                    AnimatedSizeBox(duration: 0.22) {
                        if let errorMsg {
                            ErrorBanner(message: errorMsg)
                        }
                    }

                    pages(isDark: isDark)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    BottomNav(
                        step: step,
                        isBusy: isBusy,
                        isLast: step == kSteps.count - 1,
                        isDark: isDark,
                        isUpdate: createdProjectId != nil,
                        onBack: step > 0 && !isBusy ? { goBack() } : nil,
                        onNext: isBusy
                            ? nil
                            : {
                                switch step {
                                case 0: return { nextFromInfo() }
                                case 1: return { Task { await nextFromBudget() } }
                                default: return { Task { await finish() } }
                                }
                            }(),
                        onSkip: step == 1 && !isBusy ? { Task { await nextFromBudget() } } : nil
                    )
                }
            }
        )
        .popGestureDisabled()
    }

    private func pages(isDark: Bool) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            HStack(spacing: 0) {
                StepInfo(
                    nameCtrl: $nameCtrl,
                    codeCtrl: $codeCtrl,
                    summaryCtrl: $summaryCtrl,
                    notesCtrl: $notesCtrl,
                    startDate: startDate,
                    startTime: startTime,
                    deadline: deadline,
                    withoutDeadline: withoutDeadline,
                    isDark: isDark,
                    onPickDate: { isStart in Task { await pickDate(isStart) } },
                    onPickTime: { Task { await pickTime() } },
                    onToggleDeadline: { v in withoutDeadline = v }
                )
                .frame(width: width, height: height)

                StepBudget(
                    budgetCtrl: $budgetCtrl,
                    hoursCtrl: $hoursCtrl,
                    currencyCtrl: $currencyCtrl,
                    isDark: isDark
                )
                .frame(width: width, height: height)

                StepMembers(
                    query: memberQuery,
                    selected: selectedMembers,
                    isDark: isDark,
                    canAdd: AccessRules(perm: perm, entity: entityProvider).canAddProjectMembers(existing),
                    onQueryChanged: { q in memberQuery = q },
                    onAdd: { m in
                        if !selectedMembers.contains(where: { $0.id == m.id }) {
                            selectedMembers.append(m)
                        }
                    },
                    onRemove: { id in
                        selectedMembers.removeAll { $0.id == id }
                    }
                )
                .frame(width: width, height: height)
            }
            .offset(x: -CGFloat(page) * width)
            .frame(width: width, height: height, alignment: .topLeading)
            .clipped()
        }
    }
}

private struct ProjectCloseDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AlertDialogView {
            Text(L10n.projectCloseTitle).style(nil)
        } content: {
            Text(L10n.projectCloseCreatedBody).style(nil)
        } actions: {
            FormTextButton(onPressed: { modal?.pop(false) }) {
                Text(L10n.back).style(nil)
            }
            FormTextButton(onPressed: { modal?.pop(true) }) {
                Text(L10n.projectCloseConfirm).style(TextStyle(color: AppGlass.of(colorScheme).textInk(AppColors.error)))
            }
        }
    }
}

private struct StepInfo: View {
    @Binding var nameCtrl: String
    @Binding var codeCtrl: String
    @Binding var summaryCtrl: String
    @Binding var notesCtrl: String
    let startDate: DateTime?
    let startTime: FormTimeOfDay
    let deadline: DateTime?
    let withoutDeadline: Bool
    let isDark: Bool
    let onPickDate: (Bool) -> Void
    let onPickTime: () -> Void
    let onToggleDeadline: (Bool) -> Void

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                StepTitle(
                    title: L10n.projectBasicInfo,
                    subtitle: L10n.projectBasicInfoSubtitle,
                    isDark: isDark
                )
                Spacer().frame(height: 20)

                FieldLabel(label: L10n.projectNameLabel, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $nameCtrl,
                        decoration: formInputDecoration(hintText: L10n.projectNameHint, horizontal: 14, isDark: isDark),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        textCapitalization: .words,
                        cursorColor: formCursorColor(isDark)
                    )
                }

                Spacer().frame(height: 14)

                FieldLabel(label: L10n.projectCodeLabel, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $codeCtrl,
                        decoration: formInputDecoration(hintText: L10n.projectCodeHint, horizontal: 14, isDark: isDark),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        textCapitalization: .characters,
                        cursorColor: formCursorColor(isDark)
                    )
                }

                Spacer().frame(height: 14)

                FieldLabel(label: L10n.projectStartLabel, isDark: isDark)
                Spacer().frame(height: 6)
                HStack(spacing: 0) {
                    DateBtn(
                        label: L10n.projectPickDate,
                        value: startDate,
                        isDark: isDark,
                        cardColor: cardColor,
                        onTap: { onPickDate(true) }
                    )
                    .frame(maxWidth: .infinity)
                    Spacer().frame(width: 10)
                    TimeBtn(
                        time: startTime,
                        isDark: isDark,
                        cardColor: cardColor,
                        onTap: onPickTime
                    )
                }

                Spacer().frame(height: 14)

                HStack(spacing: 0) {
                    FieldLabel(label: L10n.projectDeadlineLabel, isDark: isDark)
                    Spacer(minLength: 0)
                    Text(L10n.projectNoDeadline)
                        .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white60 : AppColors.textSecondary))
                    Spacer().frame(width: 4)
                    FormMaterialSwitch(
                        value: withoutDeadline,
                        activeThumbColor: AppColors.primary,
                        activeTrackColor: AppColors.primary.withValues(alpha: 0.4),
                        onChanged: onToggleDeadline
                    )
                    .scaleEffect(0.8)
                }
                if !withoutDeadline {
                    Spacer().frame(height: 6)
                    DateBtn(
                        label: L10n.projectPickDate,
                        value: deadline,
                        isDark: isDark,
                        cardColor: cardColor,
                        onTap: { onPickDate(false) }
                    )
                }

                Spacer().frame(height: 14)

                FieldLabel(label: L10n.projectSummaryLabel, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $summaryCtrl,
                        decoration: formInputDecoration(hintText: L10n.projectSummaryHint, horizontal: 14, isDark: isDark, multiline: true),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        textCapitalization: .sentences,
                        maxLines: 3,
                        minLines: 2,
                        cursorColor: formCursorColor(isDark)
                    )
                }

                Spacer().frame(height: 14)

                FieldLabel(label: L10n.projectNotesLabel, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $notesCtrl,
                        decoration: formInputDecoration(hintText: L10n.projectNoteHint, horizontal: 14, isDark: isDark, multiline: true),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        textCapitalization: .sentences,
                        maxLines: 3,
                        minLines: 2,
                        cursorColor: formCursorColor(isDark)
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets.fromLTRB(16, 8, 16, 24))
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

private struct StepBudget: View {
    @Binding var budgetCtrl: String
    @Binding var hoursCtrl: String
    @Binding var currencyCtrl: String
    let isDark: Bool

    @FocusState private var hoursFocused: Bool

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let hoursSuffixVisible = !hoursCtrl.isEmpty || hoursFocused

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                StepTitle(
                    title: L10n.projectBudgetSection,
                    subtitle: L10n.projectBudgetSubtitle,
                    isDark: isDark
                )
                Spacer().frame(height: 24)

                FlexRow(flexes: [3, 2], spacing: 10) {
                    VStack(alignment: .leading, spacing: 0) {
                        FieldLabel(label: L10n.projectBudgetLabel, isDark: isDark)
                        Spacer().frame(height: 6)
                        InputBox(isDark: isDark, cardColor: cardColor) {
                            InputField(
                                text: numericFilterBinding($budgetCtrl, allowComma: true),
                                decoration: formInputDecoration(
                                    hintText: "0",
                                    horizontal: 4,
                                    isDark: isDark,
                                    prefixIcon: Icons.payments_outlined
                                ),
                                style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                                keyboardType: .numberWithOptions,
                                cursorColor: formCursorColor(isDark)
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 0) {
                        FieldLabel(label: L10n.projectCurrencyLabel, isDark: isDark)
                        Spacer().frame(height: 6)
                        InputBox(isDark: isDark, cardColor: cardColor) {
                            InputField(
                                text: $currencyCtrl,
                                decoration: formInputDecoration(hintText: "IDR", horizontal: 14, isDark: isDark),
                                style: TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white : AppColors.textPrimary),
                                textCapitalization: .characters,
                                maxLength: 3,
                                cursorColor: formCursorColor(isDark)
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer().frame(height: 20)

                FieldLabel(label: L10n.projectHoursLabel, isDark: isDark)
                Spacer().frame(height: 6)
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: numericFilterBinding($hoursCtrl),
                        decoration: formInputDecoration(
                            hintText: L10n.projectHoursHint,
                            horizontal: 4,
                            isDark: isDark,
                            prefixIcon: Icons.schedule_rounded,
                            suffix: AnyView(
                                Text(L10n.hoursUnit)
                                    .style(TextStyle.bodyLarge.copyWith(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                                    .opacity(hoursSuffixVisible ? 1 : 0)
                                    .animation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.167), value: hoursSuffixVisible)
                                    .padding(.trailing, 8)
                                    .allowsHitTesting(hoursSuffixVisible)
                            )
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        keyboardType: .numberWithOptions,
                        cursorColor: formCursorColor(isDark),
                        focus: $hoursFocused
                    )
                }

                Spacer().frame(height: 24)

                HStack(spacing: 0) {
                    Icon(Icons.info_outline_rounded, size: 15, color: AppColors.info)
                    Spacer().frame(width: 8)
                    Text(L10n.projectBudgetOptionalHint(L10n.skip))
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppColors.info))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(EdgeInsets.all(12))
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(AppColors.info.withValues(alpha: 0.08))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(AppColors.info.withValues(alpha: 0.2), lineWidth: 1))
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets.fromLTRB(16, 8, 16, 24))
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

private struct StepMembers: View {
    @Environment(ProjectViewModel.self) private var provider
    let query: String
    let selected: [ProjectMemberModel]
    let isDark: Bool
    let canAdd: Bool
    let onQueryChanged: (String) -> Void
    let onAdd: (ProjectMemberModel) -> Void
    let onRemove: (Int) -> Void

    @State private var searchText = ""

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let available = provider.availableUsers.filter { u in
            query.isEmpty || u.name.lowercased().contains(query.lowercased())
        }

        VStack(alignment: .leading, spacing: 0) {
            StepTitle(
                title: L10n.projectAddMember,
                subtitle: L10n.projectAddMemberSubtitle,
                isDark: isDark
            )
            .padding(EdgeInsets.fromLTRB(16, 8, 16, 0))
            Spacer().frame(height: 12)

            if canAdd {
                InputBox(isDark: isDark, cardColor: cardColor) {
                    InputField(
                        text: $searchText,
                        decoration: formInputDecoration(
                            hintText: L10n.projectSearchMember,
                            horizontal: 4,
                            isDark: isDark,
                            prefixIcon: Icons.search_rounded
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        cursorColor: formCursorColor(isDark),
                        onChanged: onQueryChanged
                    )
                }
                .padding(.horizontal, 16)
            }

            if selected.isNotEmpty {
                Spacer().frame(height: 10)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(selected) { m in
                            MemberChip(name: m.name, onDeleted: { onRemove(m.id) })
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .frame(height: 36)
            }

            Spacer().frame(height: 8)

            Group {
                if !canAdd {
                    Text(L10n.accessDenied)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if provider.isLoadingAvailable {
                    CircularProgressIndicator(color: AppColors.primary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if available.isEmpty {
                    Text(query.isEmpty ? L10n.subTaskNoMembers : L10n.editTaskMembersUserNotFound)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(available.enumerated()), id: \.offset) { i, m in
                                let isSelected = selected.contains { $0.id == m.id }
                                MemberTile(
                                    member: m,
                                    isSelected: isSelected,
                                    isDark: isDark,
                                    cardColor: cardColor,
                                    onTap: { isSelected ? onRemove(m.id) : onAdd(m) }
                                )
                                if i < available.count - 1 {
                                    Spacer().frame(height: 8)
                                }
                            }
                        }
                        .padding(EdgeInsets.fromLTRB(16, 0, 16, 24))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct MemberChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let name: String
    let onDeleted: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text(name)
                .style(TextStyle.labelLarge.copyWith(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
            Icon(Icons.close_rounded, size: 14, color: AppGlass.of(colorScheme).chipInk(AppColors.primary))
                .frame(width: 32, height: 28)
                .contentShape(Rectangle())
                .pressable(action: onDeleted)
        }
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 8).fill(AppColors.primary.withValues(alpha: 0.1)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1))
    }
}

private struct MemberTile: View {
    let member: ProjectMemberModel
    let isSelected: Bool
    let isDark: Bool
    let cardColor: Color
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text(formMemberInitials(member.name))
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isSelected ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2))
                .frame(width: 36, height: 36)
                .background(
                    Circle().fill(
                        LinearGradient(
                            colors: isSelected ? [AppColors.primary, AppColors.primaryDark] : [AppColors.grey300, AppColors.grey400],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(member.name)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w600,
                        color: isSelected ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : (isDark ? Colors.white : AppColors.textPrimary)
                    ))
                if let email = member.email {
                    Text(email)
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ZStack {
                Icon(Icons.check_circle_rounded, size: 20, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
                    .opacity(isSelected ? 1 : 0)
                Icon(Icons.add_circle_outline_rounded, size: 20, color: isDark ? Colors.white24 : AppColors.grey300)
                    .opacity(isSelected ? 0 : 1)
            }
            .animation(.linear(duration: 0.2), value: isSelected)
        }
        .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 10))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? AppColors.primary.withValues(alpha: 0.08) : cardColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 12).strokeBorder(
                        isSelected
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : AppGlass.of(isDark ? .dark : .light).sep,
                        lineWidth: 1
                    )
                )
                .animation(.linear(duration: 0.2), value: isSelected)
        )
        .contentShape(Rectangle())
        .pressable(action: onTap)
    }
}

private struct StepBar: View {
    let currentStep: Int
    let isDark: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            ForEach(0..<kSteps.count, id: \.self) { i in
                StepCircle(index: i, current: currentStep, meta: kSteps[i], isDark: isDark)
                    .fixedSize()
                if i < kSteps.count - 1 {
                    StepLine(filled: currentStep > i)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(EdgeInsets.fromLTRB(20, 4, 20, 16))
    }
}

private struct StepCircle: View {
    let index: Int
    let current: Int
    let meta: StepMeta
    let isDark: Bool

    private func stepLabel(_ i: Int) -> String {
        switch i {
        case 0: return L10n.projectBasicInfo
        case 1: return L10n.projectBudgetSection
        case 2: return L10n.taskMembers
        default: return ""
        }
    }

    var body: some View {
        let isDone = index < current
        let isActive = index == current
        let isFuture = index > current
        let solidColor: Color = isDone
            ? AppColors.success
            : (isFuture ? (isDark ? Color(hex: 0xFF2A2A44) : AppColors.grey100) : Colors.transparent)

        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .strokeBorder(AppColors.primary.withValues(alpha: 0.25), lineWidth: 3)
                    .opacity(isActive ? 1 : 0)
                    .animation(.easeOutCubic(0.3), value: isActive)

                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [AppColors.primaryLight, AppColors.primaryDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .opacity(isActive ? 1 : 0)
                    Circle()
                        .fill(solidColor)
                    Circle()
                        .strokeBorder(isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300, lineWidth: 1)
                        .opacity(isFuture ? 1 : 0)
                }
                .boxShadow(color: AppColors.primary.withValues(alpha: isActive ? 0.45 : 0), blurRadius: 12, offset: .offset(0, 4))
                .animation(.easeOutCubic(0.3)) { content in
                    content.modifier(AnimatedSquareFrame(side: isActive ? 42 : 34))
                }
                .animation(.easeOutCubic(0.3), value: current)

                ZStack {
                    Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        .opacity(isDone ? 1 : 0)
                    Icon(
                        meta.icon,
                        size: (isActive || isDone) ? 20 : 16,
                        color: (isActive || isDone) ? Colors.white : (isFuture ? AppGlass.of(isDark ? .dark : .light).ink2 : Colors.white)
                    )
                    .transaction { $0.animation = nil }
                    .opacity(isDone ? 0 : 1)
                }
                .animation(.linear(duration: 0.22), value: isDone)
            }
            .animation(.easeOutCubic(0.3)) { content in
                content.modifier(AnimatedSquareFrame(side: isActive ? 50 : 34))
            }

            Spacer().frame(height: 4)
            Text(stepLabel(index))
                .style(TextStyle(
                    fontSize: AppFontSize.micro,
                    fontWeight: index == current ? .w700 : .w400,
                    color: index == current
                        ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)
                        : (index < current ? AppGlass.of(isDark ? .dark : .light).textInk(AppColors.success) : AppGlass.of(isDark ? .dark : .light).ink2)
                ))
                .fixedSize()
            if meta.skippable {
                Text("(\(L10n.optional.lowercased()))")
                    .style(TextStyle(fontSize: AppFontSize.micro, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .fixedSize()
            }
        }
    }
}

private struct AnimatedSquareFrame: ViewModifier, Animatable {
    var side: CGFloat

    var animatableData: CGFloat {
        get { side }
        set { side = newValue }
    }

    func body(content: Content) -> some View {
        content.frame(width: side, height: side)
    }
}

private struct StepLine: View {
    let filled: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            // Tema gelap: garis redup (grey300 di gelap justru paling terang).
            RoundedRectangle(cornerRadius: 2)
                .fill(colorScheme == .dark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300)
                .opacity(filled ? 0 : 1)
            RoundedRectangle(cornerRadius: 2)
                .fill(LinearGradient(colors: [AppColors.success, AppColors.primary], startPoint: .leading, endPoint: .trailing))
                .opacity(filled ? 1 : 0)
        }
        .animation(.linear(duration: 0.35), value: filled)
        .frame(height: 2)
        .padding(.bottom, 16)
    }
}

private struct BottomNav: View {
    @Environment(\.colorScheme) private var colorScheme
    let step: Int
    let isBusy: Bool
    let isLast: Bool
    let isDark: Bool
    let isUpdate: Bool
    let onBack: (() -> Void)?
    let onNext: (() -> Void)?
    let onSkip: (() -> Void)?

    var body: some View {
        Group {
            if onBack != nil {
                // Tiap langkah yang punya tombol Kembali. Bila tombol-tombolnya (dengan label)
                // lebih lebar daripada bilah, mis. tiga tombol langkah Anggaran dengan
                // "Perbarui & Lanjut" di iPhone 375 pt, tombol Kembali tampil sebagai ikon saja;
                // bila itu pun belum cukup (huruf sistem diperbesar), panah tombol utama dilepas
                // supaya labelnya tetap utuh (sama dengan `_BottomNav` Flutter). Di langkah
                // Anggota (Kembali + tombol utama) baris berlabel hanya perlu layar kira-kira
                // 313 pt pada huruf terbesar app (Dynamic Type dibatasi `accessibility1` di
                // `AgliftApp`), jadi di iPhone pilihan ringkasnya praktis tidak terpakai;
                // urutannya disamakan dengan Flutter, yang hurufnya bisa membesar sampai 2x.
                // Bila baris terakhir pun tidak muat, baris itu tetap dipakai dan label
                // tombol utama yang terpotong (`lineLimit(1)` di bawah).
                ViewThatFits(in: .horizontal) {
                    row(compactBack: false, nextIcon: true)
                    row(compactBack: true, nextIcon: true)
                    row(compactBack: true, nextIcon: false)
                }
            } else {
                row(compactBack: false, nextIcon: true)
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 12, 16, 12))
        .background(
            GlassSurface(
                borderRadius: .zero,
                fill: AppGlass.of(colorScheme).sheet,
                blur: 24,
                elevated: false
            ) {
                Color.clear
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func row(compactBack: Bool, nextIcon: Bool) -> some View {
        let scheme = MaterialScheme.of(colorScheme)
        let backInk = AppGlass.of(colorScheme).ink2
        let backBorder = isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300
        return HStack(spacing: 0) {
            if let onBack {
                if compactBack {
                    FormOutlinedIconOnlyButton(
                        foregroundColor: backInk,
                        borderColor: backBorder,
                        label: L10n.back,
                        onPressed: onBack
                    ) {
                        Icon(Icons.arrow_back_ios_new_rounded, size: 13)
                    }
                } else {
                    FormOutlinedIconButton(
                        foregroundColor: backInk,
                        borderColor: backBorder,
                        onPressed: onBack
                    ) {
                        Icon(Icons.arrow_back_ios_new_rounded, size: 13)
                    } label: {
                        Text(L10n.back).style(TextStyle(fontSize: AppFontSize.body))
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
            } else {
                Spacer().frame(width: 4)
            }

            // Dua tombol saja (Kembali + utama): tetap bersela 8 walau bilah sangat sempit.
            Spacer(minLength: onBack != nil && onSkip == nil ? 8 : 0)

            if let onSkip {
                TextButtonView(
                    foregroundColor: AppGlass.of(colorScheme).ink2,
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    minHeight: 40,
                    radius: 20,
                    onPressed: onSkip
                ) {
                    Text(L10n.skip)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500))
                        .frame(minWidth: 40)
                }
                .frame(minHeight: 48)
                .fixedSize(horizontal: true, vertical: false)
                Spacer().frame(width: 8)
            }

            FormFilledIconButton(
                backgroundColor: isLast ? AppColors.success : AppColors.primary,
                foregroundColor: AppGlass.labelOn(colorScheme, isLast ? AppColors.success : AppColors.primary) ?? scheme.onPrimary,
                disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
                disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
                onPressed: onNext
            ) {
                // Sama dengan Dart: `icon: !showNextIcon ? null : isBusy ? pemutar : Icon(...)`.
                if nextIcon {
                    if isBusy {
                        CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 14)
                            .frame(width: 14, height: 14)
                    } else {
                        Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 16)
                    }
                }
            } label: {
                Text(
                    isBusy
                        ? L10n.processing
                        : isLast
                            ? L10n.done
                            : step == 1
                                ? (isUpdate ? L10n.updateAndContinue : L10n.createAndContinue)
                                : L10n.next
                )
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
                // Pengaman terakhir (huruf sistem diperbesar): label terpotong rapi di satu
                // baris, tidak turun dua baris. Kembali dan Lewati tidak ikut menyusut.
                .lineLimit(1)
            }
        }
    }
}

/// Tombol Kembali tanpa label (bilah sempit): rupa dan tinggi sama dengan
/// `FormOutlinedIconButton`, lebar `AppTouch.min`; labelnya tetap untuk pembaca layar.
private struct FormOutlinedIconOnlyButton<IconContent: View>: View {
    let foregroundColor: Color
    let borderColor: Color
    let label: String
    let onPressed: () -> Void
    @ViewBuilder let icon: () -> IconContent

    var body: some View {
        Button(action: onPressed) {
            icon()
                .iconTheme(color: foregroundColor, size: 18)
                .frame(width: AppTouch.min, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor, radius: 12))
        .frame(minHeight: 48)
        .accessibilityLabel(label)
    }
}

private struct FormOutlinedIconButton<IconContent: View, Label: View>: View {
    let foregroundColor: Color
    let borderColor: Color
    let onPressed: () -> Void
    @ViewBuilder let icon: () -> IconContent
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button(action: onPressed) {
            HStack(spacing: 8) {
                icon()
                label()
            }
            .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: foregroundColor))
            .iconTheme(color: foregroundColor, size: 18)
            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
            .frame(minWidth: 64, minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor, radius: 12))
        .frame(minHeight: 48)
    }
}

private struct FormFilledIconButton<IconContent: View, Label: View>: View {
    let backgroundColor: Color
    let foregroundColor: Color
    let disabledBackgroundColor: Color
    let disabledForegroundColor: Color
    let onPressed: (() -> Void)?
    @ViewBuilder let icon: () -> IconContent
    @ViewBuilder let label: () -> Label

    var body: some View {
        let enabled = onPressed != nil
        let fg = enabled ? foregroundColor : disabledForegroundColor
        Button {
            onPressed?()
        } label: {
            HStack(spacing: 8) {
                icon()
                label()
            }
            .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
            .iconTheme(color: fg, size: 18)
            .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 12))
            .frame(minWidth: 64, minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(enabled ? backgroundColor : disabledBackgroundColor)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor, radius: 12))
        .disabled(!enabled)
        .frame(minHeight: 48)
    }
}

private struct FormTextButton<Label: View>: View {
    var foregroundColor: Color? = nil
    let onPressed: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        TextButtonView(
            foregroundColor: foregroundColor,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minHeight: 40,
            radius: 20,
            onPressed: onPressed
        ) {
            label().frame(minWidth: 40)
        }
        .frame(minHeight: 48)
    }
}

private struct StepTitle: View {
    let title: String
    let subtitle: String
    let isDark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
            Spacer().frame(height: 4)
            Text(subtitle)
                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
        }
    }
}

private struct FieldLabel: View {
    let label: String
    let isDark: Bool

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white70 : AppColors.textSecondary))
    }
}

private struct InputBox<Content: View>: View {
    let isDark: Bool
    let cardColor: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        GlassSurface(borderRadius: .circular(12)) {
            content()
        }
    }
}

private struct DateBtn: View {
    let label: String
    let value: DateTime?
    let isDark: Bool
    let cardColor: Color
    let onTap: () -> Void

    var body: some View {
        let locale = L10n.languageCode == "id" ? "id_ID" : "en_US"
        let text = value != nil ? DateFormat("d MMM yyyy", locale).format(value!) : label
        let hasValue = value != nil

        HStack(spacing: 0) {
            Icon(Icons.calendar_today_rounded, size: 15, color: hasValue ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
            Spacer().frame(width: 8)
            Text(text)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    color: hasValue ? (isDark ? Colors.white : AppColors.textPrimary) : AppGlass.of(isDark ? .dark : .light).ink2
                ))
            Spacer(minLength: 0)
        }
        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isDark ? Color(hex: 0xFF22223A) : AppColors.grey100)
                .overlay(
                    RoundedRectangle(cornerRadius: 12).strokeBorder(
                        hasValue
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : (isDark ? Color(hex: 0xFF30305A) : AppColors.grey300),
                        lineWidth: 1
                    )
                )
        )
        .contentShape(Rectangle())
        .pressable(action: onTap)
    }
}

private struct TimeBtn: View {
    let time: FormTimeOfDay
    let isDark: Bool
    let cardColor: Color
    let onTap: () -> Void

    var body: some View {
        let label = "\(String(format: "%02d", time.hour)):\(String(format: "%02d", time.minute))"

        HStack(spacing: 0) {
            Icon(Icons.access_time_rounded, size: 15, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
            Spacer().frame(width: 6)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white : AppColors.textPrimary))
        }
        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isDark ? Color(hex: 0xFF22223A) : AppColors.grey100)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.primary.withValues(alpha: 0.4), lineWidth: 1))
        )
        .contentShape(Rectangle())
        .pressable(action: onTap)
    }
}

private struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 16, color: AppColors.error)
            Spacer().frame(width: 8)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.error))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets.all(12))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(AppColors.error.withValues(alpha: 0.1))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(AppColors.error.withValues(alpha: 0.3), lineWidth: 1))
        )
        .padding(EdgeInsets.fromLTRB(16, 0, 16, 8))
    }
}

private struct AnimatedSizeBox<Content: View>: View {
    let duration: Double
    @ViewBuilder let content: () -> Content

    @State private var height: CGFloat = 0

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(alignment: .center) {
                VStack(spacing: 0) {
                    content()
                }
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                    withAnimation(.flutterEaseOut(duration)) { height = newHeight }
                }
            }
            .clipped()
    }
}

private struct FlexRow: Layout {
    let flexes: [CGFloat]
    let spacing: CGFloat

    private func widths(_ total: CGFloat, _ count: Int) -> [CGFloat] {
        let sum = flexes.prefix(count).reduce(0, +)
        let free = max(0, total - spacing * CGFloat(max(0, count - 1)))
        return (0..<count).map { sum > 0 ? free * flexes[$0] / sum : 0 }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.width ?? 0
        let ws = widths(total, subviews.count)
        var h: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            h = max(h, s.sizeThatFits(ProposedViewSize(width: ws[i], height: nil)).height)
        }
        return CGSize(width: total, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let ws = widths(bounds.width, subviews.count)
        var x = bounds.minX
        for (i, s) in subviews.enumerated() {
            s.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: ws[i], height: nil))
            x += ws[i] + spacing
        }
    }
}

private func formCursorColor(_ isDark: Bool) -> Color {
    isDark ? AppColors.primaryLight : AppColors.primary
}

private func formInputDecoration(
    hintText: String,
    horizontal: CGFloat,
    isDark: Bool,
    multiline: Bool = false,
    prefixIcon: IconData? = nil,
    suffix: AnyView? = nil
) -> InputDecoration {
    let scheme = isDark ? MaterialScheme.dark : MaterialScheme.light
    let vertical: CGFloat = 12
    return InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
        prefixIcon: prefixIcon.map { AnyView(Icon($0, size: 18, color: AppGlass.of(isDark ? .dark : .light).ink2)) },
        suffixIcon: suffix,
        filled: true,
        fillColor: scheme.inputFill,
        contentPadding: EdgeInsets(
            top: vertical,
            leading: horizontal,
            bottom: vertical,
            trailing: horizontal
        ),
        border: InputBorder.none,
        enabledBorder: .outline(radius: 12, color: scheme.inputBorder, width: 1),
        focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.5),
        suffixIconMinWidth: 0
    )
}

private func numericFilterBinding(_ binding: Binding<String>, allowComma: Bool = false) -> Binding<String> {
    Binding(
        get: { binding.wrappedValue },
        set: { newValue in
            let allowed = allowComma ? "0123456789.," : "0123456789."
            binding.wrappedValue = newValue.filter { allowed.contains($0) }
        }
    )
}

private struct FormMaterialSwitch: View {
    @Environment(\.colorScheme) private var colorScheme
    let value: Bool
    let activeThumbColor: Color
    let activeTrackColor: Color
    let onChanged: (Bool) -> Void

    @State private var position: Double
    @State private var forward = true
    @State private var reaction: Double = 0
    @State private var dragStart: Double? = nil
    @State private var dragging = false

    init(value: Bool, activeThumbColor: Color, activeTrackColor: Color, onChanged: @escaping (Bool) -> Void) {
        self.value = value
        self.activeThumbColor = activeThumbColor
        self.activeTrackColor = activeTrackColor
        self.onChanged = onChanged
        _position = State(initialValue: value ? 1 : 0)
    }

    private func animate(to target: Bool) {
        let end: Double = target ? 1 : 0
        forward = target
        let remaining = abs(end - position)
        withAnimation(.linear(duration: 0.3 * remaining)) {
            position = end
        }
    }

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        FormSwitchPaint(
            t: position,
            reaction: reaction,
            forward: forward,
            dragging: dragging,
            inactiveTrack: scheme.surfaceContainerHighest,
            activeTrack: activeTrackColor,
            inactiveOutline: scheme.outline,
            inactiveThumb: scheme.outline,
            inactivePressedThumb: scheme.onSurfaceVariant,
            activeThumb: activeThumbColor,
            inactiveReaction: scheme.onSurface.withValues(alpha: 0.1),
            activeReaction: scheme.primary.withValues(alpha: 0.1)
        )
        .frame(width: 60, height: 48)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { g in
                    if dragStart == nil {
                        dragStart = position
                        withAnimation(.linear(duration: 0.1)) { reaction = 1 }
                    }
                    if dragging || abs(g.translation.width) > 18 {
                        dragging = true
                        position = min(1, max(0, (dragStart ?? 0) + Double(g.translation.width) / 20))
                    }
                }
                .onEnded { g in
                    let wasDragging = dragging
                    dragging = false
                    dragStart = nil
                    withAnimation(.linear(duration: 0.1)) { reaction = 0 }
                    if wasDragging {
                        if (position >= 0.5) != value {
                            onChanged(!value)
                        } else {
                            animate(to: value)
                        }
                    } else if CGRect(x: 0, y: 0, width: 60, height: 48).contains(g.location) {
                        onChanged(!value)
                    }
                }
        )
        .onChange(of: value) { _, newValue in
            animate(to: newValue)
        }
    }
}

private struct FormSwitchPaint: View, Animatable {
    var t: Double
    var reaction: Double
    let forward: Bool
    let dragging: Bool
    let inactiveTrack: Color
    let activeTrack: Color
    let inactiveOutline: Color
    let inactiveThumb: Color
    let inactivePressedThumb: Color
    let activeThumb: Color
    let inactiveReaction: Color
    let activeReaction: Color

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(t, reaction) }
        set {
            t = newValue.first
            reaction = newValue.second
        }
    }

    private static func easeOutBack(_ x: Double) -> Double {
        MaterialCurves.cubic(0.175, 0.885, 0.32, 1.275, x)
    }

    private func thumbDiameter() -> CGFloat {
        if reaction >= 1 { return 28 }
        let inactive: CGFloat = t <= 0 ? 16 + 12 * reaction : 16
        let active: CGFloat = t >= 1 ? 24 + 4 * reaction : 24
        let transitional: CGFloat = 22
        let isForwardSequence = t <= 0 || (forward && t < 1)
        if isForwardSequence {
            if t < 0.11 {
                let s = t / 0.11
                return inactive + (transitional - inactive) * MaterialCurves.cubic(0.31, 0.0, 0.56, 1.0, s)
            }
            if t < 0.83 {
                let s = (t - 0.11) / 0.72
                return transitional + (active - transitional) * MaterialCurves.cubic(0.2, 0.0, 0.0, 1.0, s)
            }
            return active
        }
        if t < 0.17 {
            return inactive
        }
        if t < 0.89 {
            let s = (t - 0.17) / 0.72
            return inactive + (transitional - inactive) * (1 - MaterialCurves.cubic(0.2, 0.0, 0.0, 1.0, 1 - s))
        }
        let s = (t - 0.89) / 0.11
        return transitional + (active - transitional) * (1 - MaterialCurves.cubic(0.31, 0.0, 0.56, 1.0, 1 - s))
    }

    private func resolveThumbColor(_ colorValue: Double) -> Color {
        if reaction > 0 || (forward && t > 0 && t < 1) {
            return lerpFormColor(inactivePressedThumb, activeThumb, colorValue)
        }
        return lerpFormColor(inactiveThumb, activeThumb, colorValue)
    }

    var body: some View {
        let pos: Double = dragging ? t : (forward ? Self.easeOutBack(t) : 1 - Self.easeOutBack(1 - t))
        let colorValue: Double = dragging ? t : (forward ? MaterialCurves.easeOut(t) : MaterialCurves.easeIn(t))
        let trackColor = lerpFormColor(inactiveTrack, activeTrack, colorValue)
        let outlineColor = lerpFormColor(inactiveOutline, Colors.transparent, colorValue)
        let thumbColor = resolveThumbColor(colorValue)
        let reactionColor = lerpFormColor(inactiveReaction, activeReaction, min(1, max(0, pos)))
        let d = thumbDiameter()
        let centerX: CGFloat = 4 + 16 + CGFloat(pos) * 20
        let centerY: CGFloat = 24
        let reactionRadius: CGFloat = 20 * CGFloat(reaction)

        ZStack(alignment: .topLeading) {
            Capsule()
                .fill(trackColor)
                .overlay(Capsule().strokeBorder(outlineColor, lineWidth: 2))
                .frame(width: 52, height: 32)
                .offset(x: 4, y: 8)
            Circle()
                .fill(reactionColor)
                .frame(width: reactionRadius * 2, height: reactionRadius * 2)
                .offset(x: centerX - reactionRadius, y: centerY - reactionRadius)
                .opacity(reaction > 0 ? 1 : 0)
            Circle()
                .fill(thumbColor)
                .frame(width: d, height: d)
                .offset(x: centerX - d / 2, y: centerY - d / 2)
        }
        .frame(width: 60, height: 48, alignment: .topLeading)
    }
}

private func lerpFormColor(_ a: Color, _ b: Color, _ t: Double) -> Color {
    var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
    var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
    UIColor(a).getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
    UIColor(b).getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
    let k = CGFloat(t)
    return Color(
        .sRGB,
        red: Double(r1 + (r2 - r1) * k),
        green: Double(g1 + (g2 - g1) * k),
        blue: Double(b1 + (b2 - b1) * k),
        opacity: Double(min(1, max(0, a1 + (a2 - a1) * k)))
    )
}

private struct ProjectFormDatePickerDialog: View {
    @Environment(\.modal) private var modal
    let firstDate: DateTime
    let lastDate: DateTime
    @State private var selection: Date

    init(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) {
        self.firstDate = firstDate
        self.lastDate = lastDate
        _selection = State(initialValue: min(max(initialDate.date, firstDate.date), max(firstDate.date, lastDate.date)))
    }

    private var isId: Bool { L10n.languageCode == "id" }

    private var headline: String {
        let dt = DateTime(date: selection)
        return isId
            ? DateFormat("EEE, d MMM", "id_ID").format(dt)
            : DateFormat("EEE, MMM d", "en_US").format(dt)
    }

    private func confirm() {
        let c = DateTime.localCalendar.dateComponents([.year, .month, .day], from: selection)
        modal?.pop(DateTime(c.year ?? 1970, c.month ?? 1, c.day ?? 1))
    }

    @Environment(\.colorScheme) private var pickerScheme

    var body: some View {
        let isDarkTheme = pickerScheme == .dark
        let surface = isDarkTheme ? Color(hex: 0xFF121212) : Colors.white
        let onSurface = isDarkTheme ? Colors.white : Colors.black
        DialogShell(backgroundColor: surface, radius: 28, insetHorizontal: 16, insetVertical: 24, maxWidth: 328, minWidth: 280) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isId ? "Pilih tanggal" : "Select date")
                        .style(TextStyle.labelLarge.copyWith(color: onSurface))
                    Spacer(minLength: 0)
                    Text(headline)
                        .style(TextStyle(fontSize: 32, fontWeight: .w400, fontFamily: .w400, color: onSurface, letterSpacing: 0, height: 1.25))
                        .lineLimit(1)
                }
                .padding(EdgeInsets(top: 16, leading: 24, bottom: 12, trailing: 12))
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 120)
                FDivider(height: 1, color: onSurface)
                DatePicker(
                    "",
                    selection: $selection,
                    in: firstDate.date...max(firstDate.date, lastDate.date),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                .environment(\.locale, Locale(identifier: L10n.localeIdentifier))
                .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    FormTextButton(foregroundColor: MaterialScheme.of(pickerScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop() }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    FormTextButton(foregroundColor: MaterialScheme.of(pickerScheme).textButtonForeground ?? AppColors.primary, onPressed: confirm) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets(top: 0, leading: 12, bottom: 8, trailing: 12))
            }
        }
        .environment(\.colorScheme, isDarkTheme ? .dark : .light)
    }
}

private struct ProjectFormTimePickerDialog: View {
    @Environment(\.modal) private var modal
    @State private var selection: Date

    init(initialTime: FormTimeOfDay) {
        let now = DateTime.now()
        _selection = State(initialValue: DateTime(now.year, now.month, now.day, initialTime.hour, initialTime.minute).date)
    }

    private var isId: Bool { L10n.languageCode == "id" }

    private func confirm() {
        let c = DateTime.localCalendar.dateComponents([.hour, .minute], from: selection)
        modal?.pop(FormTimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0))
    }

    @Environment(\.colorScheme) private var pickerScheme

    var body: some View {
        let isDarkTheme = pickerScheme == .dark
        let surface = isDarkTheme ? Color(hex: 0xFF121212) : Colors.white
        let onSurface = isDarkTheme ? Colors.white : Colors.black
        DialogShell(backgroundColor: surface, radius: 28, insetHorizontal: 16, insetVertical: 24, maxWidth: 328, minWidth: 280) {
            VStack(alignment: .leading, spacing: 0) {
                Text(isId ? "Pilih waktu" : "Select time")
                    .style(TextStyle.labelMedium.copyWith(color: onSurface))
                    .padding(EdgeInsets(top: 24, leading: 24, bottom: 20, trailing: 24))
                DatePicker("", selection: $selection, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                    .environment(\.locale, Locale(identifier: L10n.localeIdentifier))
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    FormTextButton(foregroundColor: MaterialScheme.of(pickerScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop() }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    FormTextButton(foregroundColor: MaterialScheme.of(pickerScheme).textButtonForeground ?? AppColors.primary, onPressed: confirm) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets(top: 0, leading: 12, bottom: 8, trailing: 12))
            }
        }
        .environment(\.colorScheme, isDarkTheme ? .dark : .light)
    }
}

private func formMemberInitials(_ name: String) -> String {
    let parts = name.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if parts.count >= 2, let a = parts[0].first, let b = parts[1].first { return String([a, b]).uppercased() }
    return parts.first?.first.map { String($0).uppercased() } ?? "?"
}
