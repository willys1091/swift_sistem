import SwiftUI

struct SubTaskEditSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @FocusState private var descFocused: Bool
    @Environment(\.modal) private var modal
    let taskId: Int
    let isDark: Bool
    let subTask: SubTaskModel
    let usersFuture: Task<[TaskMemberModel], Never>

    @State private var titleText: String
    @State private var descText: String
    @State private var members: [TaskMemberModel]
    @State private var pendingFiles: [(path: String, name: String)] = []
    @State private var search = ""
    @State private var startDate: DateTime?
    @State private var dueDate: DateTime?
    @State private var isBusy = false
    @State private var users: [TaskMemberModel]?
    @State private var keyboard = SubTaskKeyboardTracker.shared

    private static let dateFmt = DateFormat("yyyy-MM-dd")
    private static var displayFmt: DateFormat { DateFormat("d MMM yyyy", AppDateFormatter.localeTag) }

    init(taskId: Int, isDark: Bool, subTask: SubTaskModel, usersFuture: Task<[TaskMemberModel], Never>) {
        self.taskId = taskId
        self.isDark = isDark
        self.subTask = subTask
        self.usersFuture = usersFuture
        _titleText = State(initialValue: subTask.title)
        _descText = State(initialValue: subTask.description ?? "")
        _members = State(initialValue: subTask.members.map { u in
            TaskMemberModel(id: u.id, name: u.name, email: u.email)
        })
        _startDate = State(initialValue: subTask.startDate != nil ? DateTime.tryParse(subTask.startDate!) : nil)
        _dueDate = State(initialValue: subTask.dueDate != nil ? DateTime.tryParse(subTask.dueDate!) : nil)
    }

    private var mounted: Bool { modal?.isShown ?? true }

    private func onAppearFetch() {
        let p = provider
        if !p.isSubTaskFilesFetched(taskId, subTask.id) {
            let taskId = taskId
            let subTaskId = subTask.id
            Task { await p.fetchSubTaskFiles(taskId, subTaskId) }
        }
    }

    private func pickDate(_ isStart: Bool) async {
        let now = DateTime.now()
        let initial = isStart ? (startDate ?? now) : (dueDate ?? (startDate ?? now))
        let first = isStart ? DateTime(now.year - 1) : (startDate ?? DateTime(now.year - 1))
        let picked = await subTaskShowDatePicker(
            initialDate: initial.isBefore(first) ? first : initial,
            firstDate: first,
            lastDate: DateTime(now.year + 5)
        )
        if let picked {
            if isStart {
                startDate = picked
                if let due = dueDate, due.isBefore(picked) { dueDate = nil }
            } else {
                dueDate = picked
            }
        }
    }

    private func pickAttachment(_ type: FileType) async {
        let result = await FilePicker.pickFiles(type: type, allowMultiple: true)
        guard let result, !result.isEmpty else { return }
        let picked = result.map { (path: $0.path, name: $0.name) }
        if picked.isEmpty || !mounted { return }
        pendingFiles.append(contentsOf: picked)
    }

    private func confirmDeleteFile(_ prov: MyTaskViewModel, _ file: TaskFileModel) async {
        let confirmed = await CustomAlertDialog.show(
            title: L10n.delete,
            message: L10n.filesDeleteConfirm,
            confirmLabel: L10n.delete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        if confirmed != true || !mounted { return }
        let (ok, err) = await prov.deleteSubTaskFile(taskId, subTask.id, file.id)
        if !ok && mounted {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating
            ) {
                Text(err ?? L10n.filesErrorDelete).style(nil)
            })
        }
    }

    private func doUpdate() async {
        let title = titleText.trimmed
        if title.isEmpty || isBusy { return }
        let desc = descText.trimmed

        let provider = provider
        let modal = modal
        let taskId = taskId
        let subTaskId = subTask.id

        let data: [String: Any?] = [
            "title": title,
            "description": desc.isEmpty ? nil : desc,
            "start_date": startDate != nil ? Self.dateFmt.format(startDate!) : nil,
            "due_date": dueDate != nil ? Self.dateFmt.format(dueDate!) : nil,
            "assigned_to": members.map { $0.id },
        ]

        if pendingFiles.isEmpty {
            modal?.pop()
            Task {
                let updated = await provider.updateSubTask(taskId, subTaskId, data)
                if !updated { subTaskShowError(provider, L10n.generalError) }
            }
            return
        }

        isBusy = true

        let updated = await provider.updateSubTask(taskId, subTaskId, data)

        if !updated {
            if !mounted { return }
            modal?.pop()
            subTaskShowError(provider, L10n.generalError)
            return
        }

        let (ok, _, _) = await provider.uploadSubTaskFiles(taskId, subTaskId, pendingFiles)

        if !mounted { return }
        modal?.pop()
        let total = pendingFiles.count
        ScaffoldMessenger.shared.showSnackBar(SnackBar(
            backgroundColor: ok == total ? AppColors.successStrong : AppColors.warningStrong,
            behavior: .floating
        ) {
            Text(L10n.filesUploadSuccess(ok, total)).style(nil)
        })
    }

    private func removePending(_ f: (path: String, name: String)) {
        if let index = pendingFiles.firstIndex(where: { $0.path == f.path && $0.name == f.name }) {
            pendingFiles.remove(at: index)
        }
    }

    var body: some View {
        let fieldFill = isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100

        SubTaskFitHeightLayout {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(AppColors.textDisabled)
                        .frame(width: 36, height: 4)
                        .frame(maxWidth: .infinity)
                    Spacer().frame(height: 16)

                    Text(L10n.subTaskEdit)
                        .style(TextStyle(
                            fontSize: AppFontSize.title,
                            fontWeight: .w700,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                    Spacer().frame(height: 16)

                    InputField(
                        text: $titleText,
                        decoration: InputDecoration(
                            hintText: L10n.subTaskTitleHint,
                            hintStyle: TextStyle(color: AppColors.textDisabled),
                            filled: true,
                            fillColor: fieldFill,
                            border: .outline(radius: 12, color: nil, width: 0)
                        ),
                        style: TextStyle(color: isDark ? .white : AppColors.textPrimary),
                        textInputAction: .next,
                        autofocus: true,
                        onSubmitted: { _ in descFocused = true }
                    )
                    Spacer().frame(height: 12)

                    InputField(
                        text: $descText,
                        decoration: InputDecoration(
                            hintText: L10n.subTaskDescriptionHint,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                            filled: true,
                            fillColor: fieldFill,
                            border: .outline(radius: 12, color: nil, width: 0)
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary),
                        textInputAction: .newline,
                        maxLines: 3,
                        minLines: 1,
                        focus: $descFocused
                    )
                    Spacer().frame(height: 12)

                    HStack(spacing: 0) {
                        SubTaskDateCard(
                            label: L10n.taskStart,
                            value: startDate,
                            displayFmt: Self.displayFmt,
                            isDark: isDark,
                            onTap: { Task { await pickDate(true) } },
                            onClear: startDate != nil ? { startDate = nil } : nil
                        )
                        .frame(maxWidth: .infinity)
                        Spacer().frame(width: 8)
                        SubTaskDateCard(
                            label: L10n.subTaskDateDue,
                            value: dueDate,
                            displayFmt: Self.displayFmt,
                            isDark: isDark,
                            onTap: { Task { await pickDate(false) } },
                            onClear: dueDate != nil ? { dueDate = nil } : nil
                        )
                        .frame(maxWidth: .infinity)
                    }
                    Spacer().frame(height: 12)

                    filesSection

                    Spacer().frame(height: 20)

                    SubTaskMemberSelector(
                        users: users,
                        members: $members,
                        search: $search,
                        isDark: isDark
                    )

                    Spacer().frame(height: 12)

                    if isBusy {
                        SubTaskUploadingBanner()
                    }

                    HStack(spacing: 0) {
                        SubTaskOutlinedButton(
                            foregroundColor: AppGlass.of(colorScheme).sheetAccentInk(AppColors.primary),
                            radius: 10,
                            onPressed: isBusy ? nil : { modal?.pop() }
                        ) {
                            Text(L10n.cancel).style(nil)
                        }
                        .frame(maxWidth: .infinity)
                        Spacer().frame(width: 12)
                        SubTaskFilledButton(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            radius: 10,
                            onPressed: isBusy ? nil : { Task { await doUpdate() } }
                        ) {
                            if isBusy {
                                CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 16)
                            } else {
                                Text(L10n.save).style(nil)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.only(left: 20, top: 20, right: 20, bottom: viewInsetsBottom + safeBottom + 24))
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.never)
        }
        .onAppear { onAppearFetch() }
        .task {
            users = await usersFuture.value
        }
    }

    @ViewBuilder
    private var filesSection: some View {
        let prov = provider
        let files = prov.subTaskFilesFor(taskId, subTask.id)
        let isLoading = prov.isLoadingSubTaskFilesFor(taskId, subTask.id) && files.isEmpty
        let access = AccessRules(perm: perm, entity: entityProvider)

        VStack(alignment: .leading, spacing: 0) {
            if access.canAddSubTask(prov.taskFor(taskId)) {
                HStack(spacing: 0) {
                    Text(L10n.filesAddAttachment)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? Color.white.withValues(alpha: 0.7) : AppColors.textSecondary
                        ))
                    Spacer(minLength: 0)
                    MaterialTooltip(message: L10n.filesPickGallery) {
                        SubTaskFilePickBtn(
                            icon: Icons.photo_library_rounded,
                            color: Color(hex: 0xFF00897B),
                            isDark: isDark,
                            onTap: { Task { await pickAttachment(.image) } }
                        )
                    }
                    Spacer().frame(width: 6)
                    MaterialTooltip(message: L10n.filesPickFiles) {
                        SubTaskFilePickBtn(
                            icon: Icons.folder_rounded,
                            color: AppColors.primary,
                            isDark: isDark,
                            onTap: { Task { await pickAttachment(.any) } }
                        )
                    }
                }
                Spacer().frame(height: 8)
            }
            if isLoading {
                HStack(spacing: 0) {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 12)
                    Spacer().frame(width: 8)
                    Text("...")
                        .style(TextStyle(
                            fontSize: AppFontSize.small,
                            color: isDark ? Color.white.withValues(alpha: 0.4) : AppColors.textDisabled
                        ))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.symmetric(vertical: 8))
            } else if !files.isEmpty {
                SubTaskShrinkListView(maxHeight: 180) {
                    ForEach(files) { file in
                        SubTaskFileItem(
                            file: file,
                            isDark: isDark,
                            onDelete: access.canDeleteSubTaskFile(file.uploadedBy?.id)
                                ? { Task { await confirmDeleteFile(prov, file) } }
                                : nil
                        )
                    }
                }
            }
            if !pendingFiles.isEmpty {
                Spacer().frame(height: 4)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(Array(pendingFiles.enumerated()), id: \.offset) { _, f in
                            SubTaskFileChip(
                                name: f.name,
                                isDark: isDark,
                                onRemove: { removePending(f) }
                            )
                        }
                    }
                }
            }
        }
    }
}
