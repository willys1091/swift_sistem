import SwiftUI

struct SubTaskTile: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(MyTaskViewModel.self) private var myTask
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    let subTask: SubTaskModel
    let taskId: Int
    let isDark: Bool
    let hasChildren: Bool
    let isExpanded: Bool
    let lockedByChildren: Bool
    let onToggleExpand: () -> Void
    var onTap: (() -> Void)? = nil
    var dragHandle: AnyView? = nil

    var body: some View {
        let isComplete = subTask.isComplete
        let textColor = isDark
            ? Color.white.withValues(alpha: isComplete ? 0.4 : 0.85)
            : AppColors.textPrimary.withValues(alpha: isComplete ? 0.62 : 1.0)
        let fileCount = myTask.subTaskFileCountFor(taskId, subTask.id)
        let dueLabel = subTaskDueLabel(subTask)

        HStack(spacing: 0) {
            if let dragHandle {
                dragHandle
            }
            SubTaskCheckBox(
                isComplete: isComplete,
                size: 20,
                radius: 6,
                borderWidth: 1.8,
                iconSize: 13,
                idleBorder: isDark ? Color.white.withValues(alpha: 0.45) : AppColors.textDisabled
            )
            .frame(width: 40, height: 40)
            .subTaskOnTap(myTask.isTaskLocked(taskId)
                || !AccessRules(perm: perm, entity: entityProvider).canToggleSubTask(myTask.taskFor(taskId), subTask) ? nil : lockedByChildren ? {
                subTaskShowChildrenHint()
            } : {
                let vm = myTask
                let taskId = taskId
                let subTask = subTask
                Task { await subTaskToggleFromTile(vm, taskId, subTask) }
            }, haptic: lockedByChildren ? .warning : .light) // terkunci: hanya petunjuk
            VStack(alignment: .leading, spacing: 0) {
                Text(subTask.title)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: textColor,
                        decoration: isComplete ? .lineThrough : nil,
                        decorationColor: AppColors.textDisabled
                    ))
                    .lineLimit(2)
                if !dueLabel.isEmpty {
                    Spacer().frame(height: 2)
                    HStack(spacing: 0) {
                        Icon(
                            Icons.event_rounded,
                            size: 10,
                            color: subTask.isOverdue ? AppGlass.of(colorScheme).accentInk(AppColors.error) : AppGlass.of(colorScheme).ink2
                        )
                        Spacer().frame(width: 2)
                        Text(dueLabel)
                            .style(TextStyle(
                                fontSize: AppFontSize.caption,
                                color: subTask.isOverdue ? AppGlass.of(colorScheme).textInk(AppColors.error) : AppGlass.of(colorScheme).ink2
                            ))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .subTaskOnTap(onTap)
            if !subTask.members.isEmpty {
                Spacer().frame(width: 8)
                SubTaskMemberStack(members: subTask.members, size: 20)
            }
            if fileCount > 0 {
                Spacer().frame(width: 6)
                SubTaskAttachCount(count: fileCount, isDark: isDark)
            }
            if hasChildren {
                SubTaskExpandChevron(
                    isExpanded: isExpanded,
                    size: 18,
                    idleColor: isDark ? Color.white.withValues(alpha: 0.45) : AppGlass.light.ink2
                )
                .padding(.only(left: 6))
                .contentShape(Rectangle())
                .pressable { onToggleExpand() }
            }
        }
        // 6 atas-bawah: judul dua baris + tanggal lebih tinggi dari kotak centang
        // (40), jadi tanpa ini teks menempel tepi kartu dan garis di bawahnya.
        .padding(.fromLTRB(dragHandle != nil ? 8 : 0, 6, 14, 6))
    }
}

struct SubTaskChildTile: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(MyTaskViewModel.self) private var myTask
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    let subTask: SubTaskModel
    let taskId: Int
    let isDark: Bool
    let indentLeft: CGFloat
    let hasChildren: Bool
    let isExpanded: Bool
    let lockedByChildren: Bool
    let onToggleExpand: () -> Void
    var onTap: (() -> Void)? = nil
    var dragHandle: AnyView? = nil

    var body: some View {
        let isComplete = subTask.isComplete
        let textColor = isDark
            ? Color.white.withValues(alpha: isComplete ? 0.35 : 0.7)
            : AppColors.textPrimary.withValues(alpha: isComplete ? 0.62 : 0.8)
        let fileCount = myTask.subTaskFileCountFor(taskId, subTask.id)
        let dueLabel = subTaskDueLabel(subTask)

        HStack(spacing: 0) {
            if let dragHandle {
                dragHandle
            }
            SubTaskCheckBox(
                isComplete: isComplete,
                size: 16,
                radius: 4,
                borderWidth: 1.6,
                iconSize: 10,
                idleBorder: isDark ? Color.white.withValues(alpha: 0.42) : AppColors.textDisabled
            )
            .frame(width: 40, height: 40)
            .subTaskOnTap(myTask.isTaskLocked(taskId)
                || !AccessRules(perm: perm, entity: entityProvider).canToggleSubTask(myTask.taskFor(taskId), subTask) ? nil : lockedByChildren ? {
                subTaskShowChildrenHint()
            } : {
                let vm = myTask
                let taskId = taskId
                let subTask = subTask
                Task { await subTaskToggleFromTile(vm, taskId, subTask) }
            }, haptic: lockedByChildren ? .warning : .light) // terkunci: hanya petunjuk
            VStack(alignment: .leading, spacing: 0) {
                Text(subTask.title)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: textColor,
                        decoration: isComplete ? .lineThrough : nil,
                        decorationColor: AppColors.textDisabled
                    ))
                    .lineLimit(2)
                if !dueLabel.isEmpty {
                    Spacer().frame(height: 2)
                    HStack(spacing: 0) {
                        Icon(
                            Icons.event_rounded,
                            size: 9,
                            color: subTask.isOverdue ? AppGlass.of(colorScheme).accentInk(AppColors.error) : AppGlass.of(colorScheme).ink2
                        )
                        Spacer().frame(width: 2)
                        Text(dueLabel)
                            .style(TextStyle(
                                fontSize: AppFontSize.micro,
                                color: subTask.isOverdue ? AppGlass.of(colorScheme).textInk(AppColors.error) : AppGlass.of(colorScheme).ink2
                            ))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .subTaskOnTap(onTap)
            if !subTask.members.isEmpty {
                Spacer().frame(width: 6)
                SubTaskMemberStack(members: subTask.members, size: 16)
            }
            if fileCount > 0 {
                Spacer().frame(width: 4)
                SubTaskAttachCount(count: fileCount, isDark: isDark, size: 9)
            }
            if hasChildren {
                SubTaskExpandChevron(
                    isExpanded: isExpanded,
                    size: 15,
                    idleColor: isDark ? Color.white.withValues(alpha: 0.42) : AppGlass.light.ink2
                )
                .padding(.only(left: 4))
                .contentShape(Rectangle())
                .pressable { onToggleExpand() }
            }
        }
        .padding(.fromLTRB(max(indentLeft - (dragHandle != nil ? 8 : 12), 0), 0, 14, 0))
    }
}

private func subTaskDueLabel(_ subTask: SubTaskModel) -> String {
    var dueLabel = ""
    if let dueDate = subTask.dueDate {
        if let d = DateTime.tryParse(dueDate) {
            dueLabel = DateFormat("d MMM", AppDateFormatter.localeTag).format(d)
        }
    }
    return dueLabel
}

private struct SubTaskCheckBox: View {
    let isComplete: Bool
    let size: CGFloat
    let radius: CGFloat
    let borderWidth: CGFloat
    let iconSize: CGFloat
    let idleBorder: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius)
                .fill(isComplete ? AppColors.success : Colors.transparent)
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(isComplete ? AppColors.success : idleBorder, lineWidth: borderWidth)
        }
        .frame(width: size, height: size)
        .animation(.linear(duration: 0.2), value: isComplete)
        .overlay {
            if isComplete {
                Icon(Icons.check_rounded, size: iconSize, color: .white)
            }
        }
    }
}

private struct SubTaskExpandChevron: View {
    @Environment(\.colorScheme) private var colorScheme
    let isExpanded: Bool
    let size: CGFloat
    let idleColor: Color

    var body: some View {
        Icon(
            Icons.keyboard_arrow_down_rounded,
            size: size,
            color: isExpanded ? AppGlass.of(colorScheme).accentInk(AppColors.primary) : idleColor
        )
        .animation(.easeOutCubic(0.2)) {
            $0.rotationEffect(.degrees(isExpanded ? 180 : 0))
        }
    }
}

struct SubTaskMemberPill: View {
    @Environment(\.colorScheme) private var colorScheme
    let member: TaskMemberModel
    let isDark: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            SubTaskMiniAvatar(name: member.name)
            Spacer().frame(width: 6)
            Text(member.name)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
            Spacer().frame(width: 6)
            Icon(Icons.close_rounded, size: 14, color: AppGlass.of(colorScheme).chipInk(AppColors.primary))
                .tapZone { onRemove() }
        }
        .padding(.symmetric(horizontal: 10, vertical: 6))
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

struct SubTaskMemberUserTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let member: TaskMemberModel
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            SubTaskMiniAvatar(name: member.name, size: 36)
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(member.name)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w600,
                        color: isDark ? .white : AppColors.textPrimary
                    ))
                if let email = member.email {
                    Text(email)
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(colorScheme).ink2))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Icon(Icons.add_circle_outline_rounded, size: 20, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
        }
        .padding(.symmetric(horizontal: 14, vertical: 10))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppGlass.of(colorScheme).fill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    AppGlass.of(colorScheme).sep,
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .pressable { onTap() }
        .padding(.only(bottom: 8))
    }
}

struct SubTaskAttachCount: View {
    @Environment(\.colorScheme) private var colorScheme
    let count: Int
    let isDark: Bool
    var size: CGFloat = 10

    var body: some View {
        let color = AppGlass.of(colorScheme).ink2
        HStack(spacing: 0) {
            Icon(Icons.attach_file_rounded, size: size, color: color)
            Spacer().frame(width: 2)
            Text("\(count)")
                .style(TextStyle(fontSize: size, color: color))
        }
    }
}

struct SubTaskMemberStack: View {
    let members: [SubTaskUser]
    let size: CGFloat

    private static let maxVisible = 3
    private static let overlap: CGFloat = 6.0

    var body: some View {
        let visible = Array(members.prefix(Self.maxVisible))
        let extra = members.count - visible.count
        let count = visible.count + (extra > 0 ? 1 : 0)
        let totalWidth = size + CGFloat(count - 1) * (size - Self.overlap)

        ZStack(alignment: .topLeading) {
            ForEach(Array(visible.enumerated()), id: \.offset) { i, member in
                SubTaskMiniAvatar(name: member.name, size: size)
                    .offset(x: CGFloat(i) * (size - Self.overlap))
            }
            if extra > 0 {
                Text("+\(extra)")
                    .style(TextStyle(fontSize: size * 0.32, fontWeight: .w700, color: .white))
                    .frame(width: size, height: size)
                    .background(Circle().fill(AppColors.textDisabled.withValues(alpha: 0.35)))
                    .offset(x: CGFloat(visible.count) * (size - Self.overlap))
            }
        }
        .frame(width: totalWidth, height: size, alignment: .topLeading)
        .clipped()
    }
}
