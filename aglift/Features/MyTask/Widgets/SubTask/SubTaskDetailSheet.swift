import SwiftUI

struct SubTaskDetailSheet: View {
    @Environment(\.safeBottom) private var safeBottom
    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.modal) private var modal
    @Environment(\.screenSize) private var screenSize
    @Environment(\.colorScheme) private var colorScheme
    let subTask: SubTaskModel
    let taskId: Int
    let isDark: Bool

    @State private var isComplete: Bool

    init(subTask: SubTaskModel, taskId: Int, isDark: Bool) {
        self.subTask = subTask
        self.taskId = taskId
        self.isDark = isDark
        _isComplete = State(initialValue: subTask.isComplete)
    }

    private var mounted: Bool { modal?.isShown ?? true }

    private func onAppearFetch() {
        let p = provider
        let taskId = taskId
        let subTaskId = subTask.id
        Task { await p.fetchSubTaskFiles(taskId, subTaskId) }
    }

    private func toggleStatus() {
        let wasComplete = isComplete
        let fallback = L10n.generalError
        isComplete = !isComplete
        let p = provider
        let taskId = taskId
        let subTaskId = subTask.id
        Task {
            let ok = await p.toggleSubTask(taskId, subTaskId, wasComplete)
            if ok { return }
            if mounted { isComplete = wasComplete }
            subTaskShowError(p, fallback)
        }
    }

    private func formatDate(_ raw: String?) -> String {
        guard let raw else { return "" }
        let d = DateTime.tryParse(raw)
        return d == nil ? raw : DateFormat("d MMM yyyy", AppDateFormatter.localeTag).format(d!)
    }

    private func openFile(_ file: TaskFileModel) async {
        if !file.isOpenable { return }

        var url = file.fileUrl
        if url == nil && file.hashname != nil {
            let base = AppDependencies.shared.api.baseUrl
            url = "\(base)/tasks/\(taskId)/sub-tasks/\(subTask.id)/files/\(file.id)/view"
        }

        if let url {
            let localPath = await provider.downloadFile(url, file.filename)
            if !mounted { return }
            guard let localPath else {
                ScaffoldMessenger.shared.showSnackBar(SnackBar(
                    backgroundColor: AppColors.errorStrong,
                    behavior: .floating
                ) {
                    Text(L10n.filesOpenError).style(nil)
                })
                return
            }
            let result = await OpenFilex.open(localPath)
            if !mounted { return }
            if result.type != .done && file.isExternalLink {
                if let uri = URL(string: file.externalLink!) { _ = await UrlHelper.launchUrl(uri) }
            }
            return
        }

        if file.isExternalLink {
            if let uri = URL(string: file.externalLink!) { _ = await UrlHelper.launchUrl(uri) }
        }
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

    private func showAddFileSheet() {
        let isDark = isDark
        let taskId = taskId
        let subTaskId = subTask.id
        Task {
            await Presenter.showModalBottomSheet(
                isScrollControlled: true,
                backgroundColor: .clear,
                topRadius: 0
            ) {
                SubTaskAddFileSheet(isDark: isDark, taskId: taskId, subTaskId: subTaskId)
            }
        }
    }

    private func deleteSubTask() async {
        let sub = subTask
        let confirmed = await CustomAlertDialog.show(
            title: L10n.subTaskDelete,
            message: L10n.subTaskDeleteConfirm(sub.title),
            confirmLabel: L10n.subTaskDelete,
            cancelLabel: L10n.cancel,
            confirmColor: AppColors.error
        )
        if confirmed == true && mounted {
            modal?.pop()
            let p = provider
            let taskId = taskId
            Task {
                let ok = await p.deleteSubTask(taskId, sub.id)
                if !ok {
                    subTaskShowError(p, L10n.generalError)
                }
            }
        }
    }

    var body: some View {
        let sub = subTask
        let bgColor = AppGlass.of(colorScheme).sheet
        let labelColor = AppGlass.of(colorScheme).ink2
        let textColor = isDark ? Color.white.withValues(alpha: 0.9) : AppColors.textPrimary
        let dividerColor = AppGlass.of(colorScheme).sep
        let locked = provider.isTaskLocked(taskId)
        let access = AccessRules(perm: perm, entity: entityProvider)
        let task = provider.taskFor(taskId)

        let maxH = screenSize.height * 0.88
        GlassSurface(borderRadius: .vertical(top: 20), fill: bgColor, blur: 30, elevated: false) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(AppColors.textDisabled)
                    .frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity)
                    .padding(.only(top: 12, bottom: 4))
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: 0) {
                            checkBox
                            Spacer().frame(width: 12)
                            Text(sub.title)
                                .style(TextStyle(
                                    fontSize: AppFontSize.heading,
                                    fontWeight: .w600,
                                    color: textColor,
                                    decoration: isComplete ? .lineThrough : nil,
                                    decorationColor: AppColors.textDisabled
                                ))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if !locked && access.canEditSubTask(task, sub) {
                                Spacer().frame(width: 8)
                                Icon(Icons.edit_rounded, size: 16, color: AppGlass.of(colorScheme).chipInk(AppColors.primary))
                                    .padding(.all(8))
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(AppColors.primary.withValues(alpha: 0.1))
                                    )
                                    .contentShape(Rectangle())
                                    .pressable { modal?.pop("edit") }
                            }
                        }

                        Spacer().frame(height: 20)
                        FDivider(color: dividerColor)
                        Spacer().frame(height: 16)

                        if let description = sub.description, !description.isEmpty {
                            SubTaskSectionLabel(label: L10n.subTaskDescription, color: labelColor)
                            Spacer().frame(height: 8)
                            HtmlText(description, style: TextStyle(
                                    fontSize: AppFontSize.body,
                                    color: isDark ? Color.white.withValues(alpha: 0.75) : AppGlass.of(colorScheme).ink2,
                                    height: 1.5
                                ))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.all(14))
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(isDark ? Color.white.withValues(alpha: 0.05) : AppColors.grey100)
                                )
                            Spacer().frame(height: 20)
                        }

                        if !sub.members.isEmpty {
                            SubTaskSectionLabel(label: L10n.subTaskSectionMembers, color: labelColor)
                            Spacer().frame(height: 10)
                            Wrap(spacing: 8, runSpacing: 8) {
                                ForEach(sub.members) { m in
                                    SubTaskDetailMemberChip(member: m, isDark: isDark)
                                }
                            }
                            Spacer().frame(height: 20)
                        }

                        if sub.startDate != nil || sub.dueDate != nil {
                            SubTaskSectionLabel(label: L10n.subTaskSectionDates, color: labelColor)
                            Spacer().frame(height: 10)
                            HStack(spacing: 0) {
                                if sub.startDate != nil {
                                    SubTaskDateChip(
                                        icon: Icons.play_circle_outline_rounded,
                                        label: L10n.taskStart,
                                        value: formatDate(sub.startDate),
                                        isDark: isDark,
                                        isOverdue: false
                                    )
                                }
                                if sub.startDate != nil && sub.dueDate != nil {
                                    Spacer().frame(width: 10)
                                }
                                if sub.dueDate != nil {
                                    SubTaskDateChip(
                                        icon: Icons.flag_rounded,
                                        label: L10n.subTaskDateDue,
                                        value: formatDate(sub.dueDate),
                                        isDark: isDark,
                                        isOverdue: sub.isOverdue
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer().frame(height: 20)
                        }

                        if let addedBy = sub.addedBy {
                            SubTaskSectionLabel(label: L10n.subTaskAddedBy, color: labelColor)
                            Spacer().frame(height: 10)
                            HStack(spacing: 0) {
                                SubTaskMiniAvatar(name: addedBy.name, size: 26)
                                Spacer().frame(width: 10)
                                Text(addedBy.name)
                                    .style(TextStyle(fontSize: AppFontSize.body, color: textColor))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer().frame(height: 20)
                        }

                        filesSection(labelColor: labelColor)

                        Spacer().frame(height: 20)
                        FDivider(color: dividerColor)
                        Spacer().frame(height: 16)

                        if !locked && access.canDeleteSubTask(task, sub) {
                            SubTaskOutlinedButton(
                                sideColor: AppColors.error.withValues(alpha: 0.4),
                                radius: 12,
                                padding: EdgeInsets.symmetric(vertical: 12),
                                onPressed: { Task { await deleteSubTask() } }
                            ) {
                                HStack(spacing: 8) {
                                    Icon(Icons.delete_outline_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.error))
                                    Text(L10n.subTaskDelete)
                                        .style(TextStyle(color: AppGlass.of(colorScheme).sheetAccentInk(AppColors.error)))
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.fromLTRB(20, 8, 20, 32 + safeBottom))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity)
            .frame(height: maxH)
        }
        .onAppear { onAppearFetch() }
    }

    private var checkBox: some View {
        let lockedByChildren = SubTaskTree.of(provider.subTasksFor(taskId)).hasIncompleteDescendant(subTask.id)
        let borderColor = isComplete
            ? AppColors.success
            : isDark
                ? Color.white.withValues(alpha: 0.3)
                : AppColors.textDisabled
        return ZStack {
            if isComplete {
                Icon(Icons.check_rounded, size: 14, color: Colors.white)
            }
        }
        .frame(width: 22, height: 22)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isComplete ? AppColors.success : Colors.transparent)
                .animation(.linear(duration: 0.2), value: isComplete)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(borderColor, lineWidth: 1.8)
                .animation(.linear(duration: 0.2), value: isComplete)
        )
        .padding(.only(top: 2))
        .subTaskOnTap(provider.isTaskLocked(taskId)
            || !AccessRules(perm: perm, entity: entityProvider).canToggleSubTask(provider.taskFor(taskId), subTask)
            ? nil : lockedByChildren ? { subTaskShowChildrenHint() } : { toggleStatus() }, haptic: lockedByChildren ? .warning : .light)
    }

    @ViewBuilder
    private func filesSection(labelColor: Color) -> some View {
        let prov = provider
        let sub = subTask
        let access = AccessRules(perm: perm, entity: entityProvider)
        let files = prov.subTaskFilesFor(taskId, sub.id)
        let isLoading = prov.isLoadingSubTaskFilesFor(taskId, sub.id) && files.isEmpty
        let isUploading = prov.isUploadingSubTaskFilesFor(taskId, sub.id)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SubTaskSectionLabel(label: L10n.filesAddAttachment, color: labelColor)
                if !files.isEmpty {
                    Spacer().frame(width: 6)
                    Text("\(files.count)")
                        .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w600, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
                        .padding(.symmetric(horizontal: 6, vertical: 1))
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(AppColors.primary.withValues(alpha: 0.12))
                        )
                }
            }
            if isUploading {
                HStack(spacing: 0) {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 11)
                    Spacer().frame(width: 8)
                    Text(L10n.filesUploading)
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.only(top: 6))
            }
            Spacer().frame(height: 10)
            if isLoading {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2)
                    .padding(.symmetric(vertical: 12))
                    .frame(maxWidth: .infinity)
            } else if files.isEmpty {
                HStack(spacing: 0) {
                    Icon(
                        Icons.attach_file_rounded,
                        size: 18,
                        color: isDark ? Color.white.withValues(alpha: 0.25) : AppColors.textDisabled
                    )
                    Spacer().frame(width: 10)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L10n.filesEmptySubTask)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                fontWeight: .w500,
                                color: AppGlass.of(colorScheme).ink2
                            ))
                        Spacer().frame(height: 2)
                        Text(L10n.filesEmptySubTaskDesc)
                            .style(TextStyle(
                                fontSize: AppFontSize.caption,
                                color: AppGlass.of(colorScheme).ink2
                            ))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.symmetric(horizontal: 12, vertical: 14))
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isDark ? Color.white.withValues(alpha: 0.03) : AppColors.grey100)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(
                            AppGlass.of(colorScheme).sep,
                            lineWidth: 1
                        )
                )
                .padding(.only(bottom: 10))
            } else {
                ForEach(files) { f in
                    if f.isSuccess {
                        SubTaskFileCard(
                            file: f,
                            isDark: isDark,
                            onTap: f.isOpenable ? { await openFile(f) } : nil,
                            onDelete: access.canDeleteSubTaskFile(f.uploadedBy?.id)
                                ? { Task { await confirmDeleteFile(prov, f) } }
                                : nil
                        )
                    } else {
                        SubTaskFileItem(
                            file: f,
                            isDark: isDark,
                            onTap: f.isOpenable ? { await openFile(f) } : nil,
                            onDelete: access.canDeleteSubTaskFile(f.uploadedBy?.id)
                                ? { Task { await confirmDeleteFile(prov, f) } }
                                : nil
                        )
                    }
                }
            }
            if access.canAddSubTask(provider.taskFor(taskId)) {
                SubTaskOutlinedButton(
                    sideColor: AppColors.primary.withValues(alpha: 0.4),
                    radius: 12,
                    padding: EdgeInsets.symmetric(vertical: 10),
                    onPressed: { showAddFileSheet() }
                ) {
                    HStack(spacing: 8) {
                        Icon(Icons.attach_file_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                        Text(L10n.filesAddFile)
                            .style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                    }
                }
            }
        }
    }
}

private struct SubTaskSectionLabel: View {
    let label: String
    let color: Color

    var body: some View {
        Text(label)
            .style(TextStyle(
                fontSize: AppFontSize.caption,
                fontWeight: .w700,
                color: color,
                letterSpacing: 0.5
            ))
    }
}

private struct SubTaskDetailMemberChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let member: SubTaskUser
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            SubTaskMiniAvatar(name: member.name, size: 20)
            Spacer().frame(width: 6)
            Text(member.name)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: AppGlass.of(colorScheme).chipInk(AppColors.primary)
                ))
        }
        .padding(.fromLTRB(6, 4, 10, 4))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(isDark ? AppColors.primary.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(AppColors.primary.withValues(alpha: 0.25), lineWidth: 1)
        )
    }
}

private struct SubTaskDateChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let label: String
    let value: String
    let isDark: Bool
    let isOverdue: Bool

    var body: some View {
        let color = isOverdue
            ? AppGlass.of(colorScheme).chipInk(AppColors.error)
            : AppGlass.of(colorScheme).ink2
        let bg = isOverdue
            ? AppColors.error.withValues(alpha: 0.08)
            : isDark
                ? Color.white.withValues(alpha: 0.06)
                : AppColors.grey100
        HStack(spacing: 0) {
            Icon(icon, size: 13, color: color)
            Spacer().frame(width: 6)
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .style(TextStyle(fontSize: AppFontSize.micro, color: color))
                Text(value)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: color))
            }
        }
        .padding(.symmetric(horizontal: 12, vertical: 8))
        .padding(isOverdue ? 1 : 0)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(bg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isOverdue ? AppColors.error.withValues(alpha: 0.3) : Colors.transparent, lineWidth: 1)
        )
    }
}
