import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/core/constants/app_permissions.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/my_task/models/label_model.dart';
import 'package:sistem_aglift/features/my_task/models/sub_task_model.dart';
import 'package:sistem_aglift/features/my_task/models/sub_task_order.dart';
import 'package:sistem_aglift/features/my_task/models/task_model.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/my_task/widgets/priority_utils.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';

class TaskCard extends StatefulWidget {
  final TaskModel task;
  final bool isDark;
  final VoidCallback onTap;

  const TaskCard({
    super.key,
    required this.task,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    if (aglDebugEnv['AGLIFT_CARD_EXPAND'] == '${widget.task.id}') {
      Future.delayed(const Duration(seconds: 3), () { if (mounted && !_isExpanded) _toggleExpand(); });
    }
  }

  static Color _parseHexColor(String hex) {
    try {
      final clean = hex.replaceFirst('#', '');
      return Color(int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  String _dueDateLabel() {
    final l10n = AppLocalizations.of(context);
    final task = widget.task;
    if (task.isCompleted) {
      if (task.completedAt != null) {
        return l10n.taskDoneOn(DateFormat('d MMM', DateFormatter.localeTag).format(task.completedAt!));
      }
      final d = task.dueDateTime;
      return d != null ? DateFormat('d MMM', DateFormatter.localeTag).format(d) : '';
    }
    final d = task.dueDateTime;
    if (d == null) return '';
    // isDueToday diperiksa dulu — kalau due hari ini tapi sudah lewat jam, tetap tampil "Hari ini"
    if (task.isDueToday) return l10n.dueToday;
    // Pakai perbandingan date-only supaya tidak terpengaruh jam sekarang vs jam deadline
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final dueDate = DateTime(d.year, d.month, d.day);
    if (task.isOverdue) {
      final days = todayDate.difference(dueDate).inDays;
      return l10n.daysLate(days < 1 ? 1 : days);
    }
    final diff = dueDate.difference(todayDate).inDays;
    if (diff == 1) return l10n.dueTomorrow;
    if (diff <= 7) return l10n.daysLeft(diff);
    return DateFormat('d MMM', DateFormatter.localeTag).format(d);
  }

  void _toggleExpand() {
    final provider = context.read<MyTaskProvider>();
    if (!_isExpanded && !provider.hasLoadedSubTasksFor(widget.task.id)) {
      provider.fetchSubTasks(widget.task.id);
    }
    setState(() => _isExpanded = !_isExpanded);
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.taskDeleteDialogTitle,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Text(l10n.taskDeleteDialogContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).textInk(AppColors.error)),
            child: Text(l10n.taskDeleteConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      // ignore: use_build_context_synchronously
      final provider = context.read<MyTaskProvider>();
      final success = await provider.deleteTask(widget.task.id);
      messenger.showSnackBar(SnackBar(
        content: Text(success
            ? l10n.taskDeleteSuccess
            : provider.actionError ?? l10n.taskDeleteFailed),
        backgroundColor: success ? AppColors.success : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _duplicateTask(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<MyTaskProvider>();
    final success = await provider.duplicateTask(widget.task.id);
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(success
          ? l10n.taskDuplicateSuccess
          : provider.actionError ?? l10n.taskDuplicateFailed),
      backgroundColor: success ? AppColors.success : AppColors.error,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Widget _buildMenuButton(BuildContext context, bool canDup, bool canDel) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (_) => [
        if (canDup)
          PopupMenuItem<String>(
            value: 'duplicate',
            height: 44,
            child: Row(children: [
              Icon(Icons.copy_rounded,
                  size: 16,
                  color: AppGlass.of(context).accentInk(AppColors.primary)),
              const SizedBox(width: 10),
              Text(l10n.taskMenuDuplicate),
            ]),
          ),
        if (canDel)
          PopupMenuItem<String>(
            value: 'delete',
            height: 44,
            child: Row(children: [
              Icon(Icons.delete_outline_rounded,
                  size: 16, color: AppGlass.of(context).accentInk(AppColors.error)),
              const SizedBox(width: 10),
              Text(l10n.taskMenuDelete,
                  style: TextStyle(color: AppGlass.of(context).textInk(AppColors.error))),
            ]),
          ),
      ],
      onSelected: (value) {
        if (value == 'delete') {
          _confirmDelete(context);
        } else if (value == 'duplicate') {
          _duplicateTask(context);
        }
      },
      child: const ColoredBox(
        color: Colors.transparent,
        child: SizedBox.expand(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final isDark = widget.isDark;
    final priorityColor = PriorityUtils.colorOf(task.priority);
    final perm = context.read<PermissionProvider>();
    final canDup = perm.can(AppPermissions.addTasks);
    final canDel = task.canDelete ?? perm.can(AppPermissions.deleteTasks);
    final hasMenu = canDup || canDel;

    return GestureDetector(
      onTap: widget.onTap,
      child: GlassSurface(
        outline: task.isOverdue && !task.isCompleted
            ? AppColors.error.withValues(alpha: 0.45)
            : null,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Main card content ─────────────────────────────────────
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Priority stripe
                      Container(width: 4, color: priorityColor),

                      // Content
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Row 1: chevron (kiri) + heading + status badge + 3-dot
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Chevron toggle — hanya tampil jika ada subtask
                                  if (task.subTaskCount > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: AnimatedRotation(
                                        turns: _isExpanded ? 0.5 : 0,
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeOutCubic,
                                        child: Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 20,
                                          color: _isExpanded
                                              ? AppGlass.of(context).accentInk(AppColors.primary)
                                              : AppGlass.of(context).ink2,
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      task.heading,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? Colors.white.withValues(
                                                alpha: task.isCompleted ? 0.5 : 1.0)
                                            : AppColors.textPrimary.withValues(
                                                alpha: task.isCompleted ? 0.5 : 1.0),
                                        height: 1.35,
                                        decoration: task.isCompleted
                                            ? TextDecoration.lineThrough
                                            : null,
                                        decorationColor: AppColors.textDisabled,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (task.boardColumnName != null) ...[
                                    const SizedBox(width: 8),
                                    _StatusBadge(
                                      label: PriorityUtils.columnLabel(task.boardColumnName!),
                                      color: PriorityUtils.statusColorOf(task.boardColumnSlug),
                                      isCompleted: task.isCompleted,
                                    ),
                                  ],
                                  // 3-dot action menu (duplicate / delete)
                                  if (hasMenu)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 6),
                                      child: Icon(
                                        Icons.more_vert_rounded,
                                        size: 18,
                                        color: isDark
                                            ? Colors.white.withValues(alpha: 0.4)
                                            : AppGlass.of(context).ink2,
                                      ),
                                    ),

                                ],
                              ),

                              // Row 2 + Row 3: layout bergantung pada ada/tidaknya project
                              const SizedBox(height: 8),
                              if (task.projectName?.isNotEmpty ?? false) ...[
                                // Ada project:
                                // Row 2 = project name (full width) + due date — avatar tidak di sini
                                //         supaya project name punya ruang penuh
                                // Row 3 = priority (kiri) + avatars (kanan, tepat di bawah due date)
                                Row(
                                  children: [
                                    Icon(Icons.folder_outlined,
                                        size: 11, color: AppGlass.of(context).ink2),
                                    const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        task.projectName!,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: AppGlass.of(context).ink2),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    _DueDatePill(task: task, label: _dueDateLabel()),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    _MiniBadge(
                                      label: PriorityUtils.labelOf(task.priority),
                                      color: priorityColor,
                                    ),
                                    const Spacer(),
                                    if (task.members.isNotEmpty)
                                      _MemberAvatars(members: task.members),
                                  ],
                                ),
                              ] else ...[
                                // Tidak ada project: priority + avatars + due date dalam 1 row
                                // Priority tidak pakai Expanded, jadi avatars di tengah tidak masalah
                                Row(
                                  children: [
                                    _MiniBadge(
                                      label: PriorityUtils.labelOf(task.priority),
                                      color: priorityColor,
                                    ),
                                    const Spacer(),
                                    if (task.members.isNotEmpty) ...[
                                      _MemberAvatars(members: task.members),
                                      const SizedBox(width: 8),
                                    ],
                                    _DueDatePill(task: task, label: _dueDateLabel()),
                                  ],
                                ),
                              ],

                              // Row 4: category + labels (member avatars sudah dipindah ke atas)
                              if (task.categoryName != null || task.labels.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 5,
                                  runSpacing: 4,
                                  children: [
                                    if (task.categoryName != null)
                                      _MiniBadge(
                                        label: task.categoryName!,
                                        color: AppColors.teal,
                                      ),
                                    ...task.labels.map((l) => _MiniBadge(
                                          label: l.labelName,
                                          color: _parseHexColor(l.color),
                                        )),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Accordion: subtask list ───────────────────────────────
                ClipRect(
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topCenter,
                    child: _isExpanded
                        ? _SubTaskAccordion(
                            taskId: task.id,
                            isDark: isDark,
                            locked: task.isContentLocked,
                            onViewMore: widget.onTap,
                          )
                        : const SizedBox(width: double.infinity, height: 0),
                  ),
                ),
              ],
            ),
            if (task.subTaskCount > 0)
              Positioned(
                left: 4,
                top: 2,
                width: 38,
                height: 40,
                child: GestureDetector(
                  onTap: _toggleExpand,
                  behavior: HitTestBehavior.opaque,
                ),
              ),
            if (hasMenu)
              Positioned(
                right: 0,
                top: 1,
                width: 36,
                height: 40,
                child: _buildMenuButton(context, canDup, canDel),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Accordion — subtask list inside TaskCard
// ─────────────────────────────────────────────────────────────────────────────
class _SubTaskAccordion extends StatelessWidget {
  final int taskId;
  final bool isDark;
  final bool locked;
  final VoidCallback onViewMore;

  static const int _maxVisible = 5;

  const _SubTaskAccordion({
    required this.taskId,
    required this.isDark,
    required this.locked,
    required this.onViewMore,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyTaskProvider>();
    // Only show top-level subtasks (nodes == 0) in accordion
    final allSubTasks = provider.subTasksFor(taskId)
        .where((s) => s.nodes == 0)
        .toList();
    // Kunci kotak status dihitung dari semua subtask, termasuk anak-cucunya.
    final tree = SubTaskTree.of(provider.subTasksFor(taskId));
    final isLoading = provider.isLoadingSubTasksFor(taskId);
    final visible = allSubTasks.take(_maxVisible).toList();
    final hasMore = allSubTasks.length > _maxVisible;

    final divColor = AppGlass.of(context).sep;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(height: 1, color: divColor),

        if (isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          )
        else if (allSubTasks.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Text(
              AppLocalizations.of(context).subTaskEmpty,
              style: TextStyle(
                fontSize: 12,
                color: AppGlass.of(context).ink2,
              ),
            ),
          )
        else ...[
          ListView.separated(
            padding: EdgeInsets.fromLTRB(0, 8, 0, hasMore ? 0 : 8),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: visible.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: divColor),
            itemBuilder: (context, i) => _SubTaskRow(
              subTask: visible[i],
              taskId: taskId,
              isDark: isDark,
              locked: locked,
              lockedByChildren: tree.hasIncompleteDescendant(visible[i].id),
            ),
          ),

          // "View More" button
          if (hasMore) ...[
            Divider(height: 1, color: divColor),
            GestureDetector(
              onTap: onViewMore,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      size: 14,
                      color: AppGlass.of(context).accentInk(AppColors.primary).withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.of(context).subTaskViewAll(allSubTasks.length),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppGlass.of(context).accentInk(AppColors.primary),
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: AppGlass.of(context).accentInk(AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _SubTaskRow extends StatelessWidget {
  final SubTaskModel subTask;
  final int taskId;
  final bool isDark;
  final bool locked;
  /// Ada sub-item yang belum selesai di bawahnya: kotak status dikunci.
  final bool lockedByChildren;

  const _SubTaskRow({
    required this.subTask,
    required this.taskId,
    required this.isDark,
    required this.locked,
    required this.lockedByChildren,
  });

  /// Sama dengan kotak di tab Subtask: tap pada kotak yang terkunci karena
  /// sub-item hanya menjelaskan alasannya.
  void _showChildrenHint(BuildContext context) {
    Fluttertoast.showToast(
      msg: AppLocalizations.of(context).subTaskFinishChildrenFirst,
      timeInSecForIosWeb: 2,
    );
  }

  Future<void> _toggle(BuildContext context) async {
    final provider = context.read<MyTaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final fallback = AppLocalizations.of(context).generalError;
    final ok = await provider.toggleSubTask(
      taskId,
      subTask.id,
      subTask.isComplete,
    );
    if (!ok) {
      messenger.showSnackBar(SnackBar(
        content: Text(provider.actionError ?? fallback),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isComplete = subTask.isComplete;
    final textColor = isDark
        ? Colors.white.withValues(alpha: isComplete ? 0.5 : 0.85)
        : AppColors.textPrimary.withValues(alpha: isComplete ? 0.62 : 1.0);

    // Due date label
    String dueLabel = '';
    if (subTask.dueDate != null) {
      final d = DateTime.tryParse(subTask.dueDate!);
      if (d != null) {
        dueLabel = DateFormat('d MMM', DateFormatter.localeTag).format(d);
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 16, 2),
      child: Row(
        children: [
          // Checkbox
          GestureDetector(
            onTap: locked
                ? null
                : lockedByChildren
                    ? () => _showChildrenHint(context)
                    : () => _toggle(context),
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isComplete ? AppColors.success : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isComplete
                          ? AppColors.success
                          : isDark
                              ? Colors.white.withValues(alpha: 0.3)
                              : AppColors.textDisabled,
                      width: 1.8,
                    ),
                  ),
                  child: isComplete
                      ? const Icon(Icons.check_rounded,
                          size: 13, color: Colors.white)
                      : null,
                ),
              ),
            ),
          ),

          // Title
          Expanded(
            child: Text(
              subTask.title,
              style: TextStyle(
                fontSize: 13,
                color: textColor,
                decoration:
                    isComplete ? TextDecoration.lineThrough : null,
                decorationColor: AppColors.textDisabled,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          // Due date chip
          if (dueLabel.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: subTask.isOverdue
                    ? AppColors.error.withValues(alpha: 0.1)
                    : isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : AppColors.grey100,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                dueLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: subTask.isOverdue
                      ? AppGlass.of(context).chipInk(AppColors.error)
                      : AppGlass.of(context).ink2,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reusable sub-widgets (unchanged from original)
// ─────────────────────────────────────────────────────────────────────────────
class _CodeBadge extends StatelessWidget {
  final String code;
  final bool isDark;

  const _CodeBadge({required this.code, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.08),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppGlass.of(context).chipInk(AppColors.primary),
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _DueDatePill extends StatelessWidget {
  final TaskModel task;
  final String label;

  const _DueDatePill({required this.task, required this.label});

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox.shrink();

    final isOverdue = task.isOverdue && !task.isCompleted;
    final isToday = task.isDueToday && !task.isCompleted;
    final isCompleted = task.isCompleted;

    final Color textColor = AppGlass.of(context).chipInk(isCompleted
        ? AppColors.success
        : isOverdue
            ? AppColors.error
            : isToday
                ? const Color(0xFFF57C00)
                : AppGlass.of(context).ink2);

    final Color? bgColor =
        isOverdue ? AppColors.error.withValues(alpha: 0.1) : null;

    return Container(
      padding: bgColor != null
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
          : EdgeInsets.zero,
      decoration: bgColor != null
          ? BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(6),
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCompleted
                ? Icons.check_circle_rounded
                : isOverdue
                    ? Icons.warning_amber_rounded
                    : Icons.event_rounded,
            size: 11,
            color: textColor,
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppGlass.of(context).chipInk(color),
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final bool isCompleted;

  const _StatusBadge({
    required this.label,
    required this.color,
    this.isCompleted = false,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 108),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withValues(alpha: 0.28), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Glowing status dot
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: isCompleted
                    ? null
                    : [
                        BoxShadow(
                          color: color.withValues(alpha: 0.45),
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ],
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppGlass.of(context).chipInk(color),
                  letterSpacing: 0.15,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberAvatars extends StatelessWidget {
  final List members;

  const _MemberAvatars({required this.members});

  @override
  Widget build(BuildContext context) {
    final show = members.take(3).toList();
    final extra = members.length - 3;

    return SizedBox(
      height: 22,
      child: Stack(
        children: [
          ...List.generate(show.length, (i) {
            final m = show[i];
            return Positioned(
              left: i * 14.0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryLight, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.darkSurface
                        : Colors.white,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    (m.name as String).isNotEmpty
                        ? (m.name as String)[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          }),
          if (extra > 0)
            Positioned(
              left: show.length * 14.0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withValues(alpha: 0.12)
                      : AppColors.grey300,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.darkSurface
                        : Colors.white,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    '+$extra',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: AppGlass.of(context).ink2,
                    ),
                  ),
                ),
              ),
            ),
          // Invisible width spacer
          SizedBox(
              width: (show.length * 14.0) + 22 + (extra > 0 ? 14.0 : 0)),
        ],
      ),
    );
  }
}