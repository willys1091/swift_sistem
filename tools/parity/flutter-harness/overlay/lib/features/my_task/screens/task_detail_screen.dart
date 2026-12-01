import 'package:sistem_aglift/debug_env.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/constants/app_permissions.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/my_task/models/task_file_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_requirements.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/my_task/widgets/activity_tab/activity_tab_body.dart';
import 'package:sistem_aglift/features/my_task/widgets/edit_task_sheet.dart';
import 'package:sistem_aglift/features/my_task/widgets/priority_utils.dart';
import 'package:sistem_aglift/features/my_task/widgets/sub_task_section.dart';
import 'package:sistem_aglift/features/my_task/widgets/task_detail_widgets.dart';
import 'package:sistem_aglift/features/my_task/widgets/task_input_widgets.dart';
import 'package:sistem_aglift/features/permission/models/access_rules.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/capsule_key.dart';
import 'package:sistem_aglift/shared/widgets/centered_refresh_indicator.dart';
import 'package:sistem_aglift/shared/widgets/completed_bar.dart';
import 'package:sistem_aglift/shared/widgets/html_text.dart';
import 'package:sistem_aglift/shared/widgets/locked_hint.dart';
import 'package:sistem_aglift/shared/widgets/requirement_chip.dart';
import 'package:sistem_aglift/shared/widgets/segmented_tab_bar.dart';

class TaskDetailScreen extends StatefulWidget {
  static const int tabSubTasks = 1;
  static const int tabActivity = 2;
  static const int tabFiles = 3;

  final int taskId;
  final TaskModel? initialTask;
  final int initialTab;

  const TaskDetailScreen({
    super.key,
    required this.taskId,
    this.initialTask,
    this.initialTab = 0,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  static Color _parseHexColor(String hex) {
    try {
      final clean = hex.replaceFirst('#', '');
      return Color(int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }
  final _commentCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _commentFocus = FocusNode();
  bool _showCommentInput = false;
  bool _showNoteInput = false;

  // Tombol "Tandai selesai" / "Buka kembali" sedang mengubah status.
  bool _changingStatus = false;
  // Task terakhir yang dimuat untuk layar ini — tetap tampil selama provider
  // memegang task lain (mis. saat task dependensi dibuka dari chip syarat).
  TaskModel? _lastTask;

  final ScrollController _detailScrollCtrl = ScrollController();
  final ScrollController _subTaskScrollCtrl = ScrollController();
  final ScrollController _filesScrollCtrl = ScrollController();
  // Stable merged listenable — created once so ListenableBuilder never
  // re-subscribes to a potentially-disposed controller during a late rebuild.
  late final Listenable _scrollListenable;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
    _scrollListenable = Listenable.merge(
        [_tabCtrl, _detailScrollCtrl, _subTaskScrollCtrl, _filesScrollCtrl]);
    final debugTab = int.tryParse(aglDebugEnv['AGLIFT_TASK_TAB'] ?? '');
    if (debugTab != null) {
      Future.delayed(const Duration(milliseconds: 1500), () { if (mounted) _tabCtrl.animateTo(debugTab); });
    }
    final debugInput = aglDebugEnv['AGLIFT_TASK_INPUT'];
    if (debugInput == 'comment' || debugInput == 'note') {
      Future.delayed(const Duration(milliseconds: 3000), () {
        if (!mounted) return;
        if (debugInput == 'note') {
          setState(() => _showNoteInput = true);
          return;
        }
        setState(() => _showCommentInput = true);
        Future.delayed(const Duration(milliseconds: 100), () {
          _commentFocus.requestFocus();
        });
      });
    }
    // Rebuild when tab has settled (not during animation) — needed for FABs.
    _tabCtrl.addListener(() {
      if (mounted && !_tabCtrl.indexIsChanging) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<MyTaskProvider>();
      provider.fetchTaskDetail(widget.taskId);
      provider.fetchBoardColumns();
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _detailScrollCtrl.dispose();
    _subTaskScrollCtrl.dispose();
    _filesScrollCtrl.dispose();
    _commentCtrl.dispose();
    _noteCtrl.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<MyTaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await provider.fetchTaskDetail(widget.taskId);
    if (!mounted) return;
    final err = provider.detailError;
    if (err != null) {
      messenger.showSnackBar(SnackBar(
        content: Text(err),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Consumer<MyTaskProvider>(
      builder: (context, provider, _) {
        final current = provider.currentTask;
        if (current?.id == widget.taskId) _lastTask = current;
        final task = _lastTask ?? widget.initialTask;

        if (provider.isLoadingDetail && task == null) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              flexibleSpace: const GlassBarBackground(),
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                color: isDark ? Colors.white : AppColors.textPrimary,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: const Center(
              child: CircularProgressIndicator(
                  color: AppColors.primary, strokeWidth: 2.5),
            ),
          );
        }

        if (task == null) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              flexibleSpace: const GlassBarBackground(),
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                color: isDark ? Colors.white : AppColors.textPrimary,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 48, color: AppColors.textDisabled),
                  const SizedBox(height: 12),
                  Text(
                    provider.detailError ?? l10n.taskNotFound,
                    style: TextStyle(color: AppGlass.of(context).ink2),
                  ),
                  TextButton(
                    onPressed: () =>
                        provider.fetchTaskDetail(widget.taskId),
                    child: Text(l10n.retry,
                        style: TextStyle(color: AppGlass.of(context).accentInk(AppColors.primary))),
                  ),
                ],
              ),
            ),
          );
        }

        final priorityColor = PriorityUtils.colorOf(task.priority);
        final onActivity = _tabCtrl.index == 2;
        final perm = context.watch<PermissionProvider>();
        final access = AccessRules.of(context);
        final locked          = task.isContentLocked;
        final canAddNote      = access.canAddNote(task) && !locked;
        final canAddComment   = access.canAddComment(task) && !locked;
        final canChangeStatus = task.canChangeStatus ?? perm.can(AppPermissions.changeStatus);
        final canEditTask     = task.canEdit ?? perm.can(AppPermissions.editTasks);

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: _buildAppBar(context, task, priorityColor, isDark, canEditTask),
          body: Stack(
            children: [
              Positioned.fill(
                child: TabBarView(
                  controller: _tabCtrl,
                  children: [
                      // ── Tab 0: Detail ─────────────────────────────────
                      // CenteredRefreshIndicator di dalam tab (depth 0) agar
                      // tidak terganggu koordinasi NestedScrollView.
                      CenteredRefreshIndicator(
                        onRefresh: _refresh,
                        child: SingleChildScrollView(
                          controller: _detailScrollCtrl,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildHeader(context, task, provider,
                                  priorityColor,
                                  canChangeStatus: canChangeStatus,
                                  isDark: isDark),
                              const SizedBox(height: 16),
                              _buildInfoSection(context, task, isDark),
                              if (htmlToPlainText(task.description).isNotEmpty) ...[
                                const SizedBox(height: 16),
                                _buildDescription(context, task, isDark),
                              ],
                              if (task.members.isNotEmpty) ...[
                                const SizedBox(height: 20),
                                _buildMembers(context, task, isDark),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // ── Tab 1: Sub Tasks ──────────────────────────────
                      // Column layout: header di atas (natural height),
                      // CenteredRefreshIndicator langsung wrapping
                      // SingleChildScrollView di bawahnya — sama seperti
                      // Activity tab agar gesture tidak ambigu.
                      SubTaskSection(
                        taskId: task.id,
                        isDark: isDark,
                        builder: (header, body) => Column(
                          children: [
                            header,
                            Expanded(
                              child: CenteredRefreshIndicator(
                                onRefresh: _refresh,
                                child: SingleChildScrollView(
                                  controller: _subTaskScrollCtrl,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 8, 16, 100),
                                  child: body,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ── Tab 2: Aktivitas ──────────────────────────────
                      // PTR di-handle di dalam ActivityTabBody, langsung
                      // wrapping SingleChildScrollView-nya.
                      ActivityTabBody(
                        provider: provider,
                        isDark: isDark,
                        taskId: task.id,
                        onRefresh: _refresh,
                      ),

                      // ── Tab 3: Files ──────────────────────────────────
                      _FilesTab(
                        taskId: task.id,
                        isDark: isDark,
                        scrollCtrl: _filesScrollCtrl,
                      ),
                    ],
                  ),
                ),

              // ── Scroll to top button ─────────────────────────────────────
              ListenableBuilder(
                listenable: _scrollListenable,
                builder: (_, _) {
                  final activeCtrl = _tabCtrl.index == 0
                      ? _detailScrollCtrl
                      : _tabCtrl.index == 1
                          ? _subTaskScrollCtrl
                          : _tabCtrl.index == 3
                              ? _filesScrollCtrl
                              : null;
                  final canShow = activeCtrl != null &&
                      activeCtrl.hasClients &&
                      activeCtrl.offset > 200;
                  return Positioned(
                    right: 16,
                    bottom: MediaQuery.of(context).padding.bottom + 80,
                    child: AnimatedOpacity(
                      opacity: canShow ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: !canShow,
                        child: GestureDetector(
                          onTap: () => activeCtrl?.animateTo(
                            0,
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOut,
                          ),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x590B5FCC),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.keyboard_arrow_up_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              // ── Note input (sticky bottom) ────────────────────────────────
              if (onActivity && _showNoteInput && canAddNote)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: TaskNoteInput(
                    controller: _noteCtrl,
                    isDark: isDark,
                    isSubmitting: provider.isSubmittingNote,
                    onSubmit: () => _submitNote(context, provider, task.id),
                    onCancel: () {
                      setState(() => _showNoteInput = false);
                      _noteCtrl.clear();
                    },
                  ),
                ),

              // ── Comment input (sticky bottom) ────────────────────────────
              if (onActivity && _showCommentInput && canAddComment)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: TaskCommentInput(
                    controller: _commentCtrl,
                    focusNode: _commentFocus,
                    isSubmitting: provider.isSubmittingComment,
                    isDark: isDark,
                    onSubmit: () => _submitComment(context, provider, task.id),
                    onCancel: () {
                      setState(() => _showCommentInput = false);
                      _commentCtrl.clear();
                      _commentFocus.unfocus();
                    },
                  ),
                ),
            ],
          ),
          // FABs only on Activity tab — gated by permission
          floatingActionButton: onActivity && !(_showCommentInput || _showNoteInput) && (canAddNote || canAddComment)
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canAddNote) ...[
                      FloatingActionButton.small(
                        heroTag: 'fab_note',
                        tooltip: l10n.taskNotes,
                        onPressed: () => setState(() => _showNoteInput = true),
                        backgroundColor: AppColors.teal,
                        child: const Icon(Icons.sticky_note_2_rounded,
                            color: Colors.white, size: 18),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (canAddComment)
                      FloatingActionButton(
                        heroTag: 'fab_comment',
                        tooltip: l10n.taskComments,
                        onPressed: () {
                          setState(() => _showCommentInput = true);
                          Future.delayed(const Duration(milliseconds: 100), () {
                            _commentFocus.requestFocus();
                          });
                        },
                        backgroundColor: AppColors.primary,
                        child: const Icon(Icons.comment_rounded,
                            color: Colors.white),
                      ),
                  ],
                )
              : null,
        );
      },
    );
  }

  AppBar _buildAppBar(BuildContext context, TaskModel task,
      Color priorityColor, bool isDark, bool canEdit) {
    final l10n = AppLocalizations.of(context);

    return AppBar(
      backgroundColor: Colors.transparent,
      flexibleSpace: const GlassBarBackground(),
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        color: isDark ? Colors.white : AppColors.textPrimary,
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        if (canEdit)
          IconButton(
            icon: Icon(Icons.edit_rounded,
                size: 20, color: isDark ? Colors.white70 : AppColors.textSecondary),
            tooltip: AppLocalizations.of(context).editTaskSheetTitle,
            onPressed: () async {
              final saved = await showEditTaskSheet(context, task);
              if (saved && mounted) {
                // fetchTaskDetail sudah dipanggil di dalam sheet; tidak perlu lagi di sini
              }
            },
          ),
      ],
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Priority dot
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: priorityColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            task.taskShortCode ?? AppLocalizations.of(context).taskDetailFallbackTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(46),
        child: Column(
          children: [
            // Thin priority color separator above tabs
            Container(
              height: 1.5,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    priorityColor.withValues(alpha: 0.35),
                    priorityColor.withValues(alpha: 0.55),
                    priorityColor.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
                ),
              ),
            ),
            // Tab bar segmented; 4 + 40 + 4.5 = tinggi TabBar sebelumnya (48.5).
            SegmentedTabBar(
              controller: _tabCtrl,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4.5),
              tabs: [
                Text(l10n.tabDetail),
                Text(l10n.tabSubTasks),
                Text(l10n.tabActivity),
                Text(l10n.tabFiles),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Header kaca: judul, status + badge, lalu tombol "Tandai selesai" +
  //    syarat yang belum terpenuhi, atau bar ringkas task yang sudah selesai.
  Widget _buildHeader(
    BuildContext context,
    TaskModel task,
    MyTaskProvider provider,
    Color priorityColor, {
    required bool canChangeStatus,
    required bool isDark,
  }) {
    final completed = task.isContentLocked;
    return GlassSurface(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeading(task, isDark),
          const SizedBox(height: 12),
          _buildBadges(
            context,
            task,
            priorityColor,
            status: _StatusDropdownBadge(
              task: task,
              columns: provider.boardColumns,
              provider: provider,
              // Task selesai dibuka lewat "Buka kembali", bukan dropdown.
              canChange: canChangeStatus && !completed,
            ),
          ),
          if (completed) ...[
            const SizedBox(height: 14),
            _buildCompletedBar(context, task, provider,
                canChangeStatus: canChangeStatus),
          ] else if (canChangeStatus) ...[
            const SizedBox(height: 14),
            _buildCompleteAction(context, task, provider),
          ],
        ],
      ),
    );
  }

  /// Kapsul "Tandai selesai" + "Untuk menyelesaikan:" dan chip tiap syarat
  /// (aturan `TaskService::completionBlockers` api-main). Syarat yang datanya
  /// belum diketahui tidak ditampilkan; penolakan server tetap jadi cadangan.
  Widget _buildCompleteAction(
      BuildContext context, TaskModel task, MyTaskProvider provider) {
    final l10n = AppLocalizations.of(context);
    final access = AccessRules.of(context);
    // Daftar file hanya lengkap bila user boleh melihat semua file task.
    final filesVisible = access.canViewAllTaskFiles;
    final filesKnown = filesVisible && provider.hasLoadedFilesFor(task.id);
    final subTasksKnown = provider.hasLoadedSubTasksFor(task.id);
    final checking = provider.isLoadingDependencyFor(task) ||
        (filesVisible && !filesKnown && provider.isLoadingFilesFor(task.id)) ||
        (!subTasksKnown && provider.isLoadingSubTasksFor(task.id));
    final requirements = TaskRequirements.of(
      task,
      dependency: provider.dependencyOf(task),
      files: filesKnown ? provider.filesFor(task.id) : null,
      subTasks: subTasksKnown ? provider.subTasksFor(task.id) : null,
    );
    final completedColumn =
        _columnWithSlug(provider.boardColumns, 'completed');
    final ready =
        requirements.isEmpty && !checking && completedColumn != null;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        CapsuleKey(
          icon: Icons.check_rounded,
          label: l10n.taskMarkComplete,
          tone: CapsuleTone.success,
          enabled: ready,
          loading: _changingStatus,
          tooltip:
              requirements.isNotEmpty ? l10n.taskRequirementsFirst : null,
          onPressed: ready
              ? () => _changeStatus(task, completedColumn)
              : null,
        ),
        if (requirements.isNotEmpty)
          RequirementList(
            label: l10n.taskRequirementsLabel,
            chips: [
              for (final requirement in requirements)
                _buildRequirementChip(task, requirement, l10n),
            ],
          ),
      ],
    );
  }

  Widget _buildRequirementChip(
      TaskModel task, TaskRequirement requirement, AppLocalizations l10n) {
    return switch (requirement.kind) {
      TaskRequirementKind.dependency => RequirementChip(
          icon: Icons.link_rounded,
          label: l10n.taskRequirementDependency(requirement.dependencyTitle!),
          onTap: () => _openDependency(task),
        ),
      TaskRequirementKind.file => RequirementChip(
          icon: Icons.attach_file_rounded,
          label: l10n.taskRequirementFile,
          onTap: () => _tabCtrl.animateTo(TaskDetailScreen.tabFiles),
        ),
      TaskRequirementKind.subTasks => RequirementChip(
          icon: Icons.format_list_bulleted_rounded,
          label: l10n.taskRequirementSubTasks(
              requirement.done, requirement.total),
          onTap: () => _tabCtrl.animateTo(TaskDetailScreen.tabSubTasks),
        ),
    };
  }

  /// Bar task yang sudah selesai: tanggal selesai, catatan kunci, dan
  /// "Buka kembali" bila user boleh mengubah status.
  Widget _buildCompletedBar(
    BuildContext context,
    TaskModel task,
    MyTaskProvider provider, {
    required bool canChangeStatus,
  }) {
    final l10n = AppLocalizations.of(context);
    final completedAt = task.completedAt;
    final reopenColumn = _reopenColumn(provider.boardColumns);
    final canReopen = canChangeStatus && reopenColumn != null;
    return CompletedBar(
      title: completedAt != null
          ? l10n.taskCompletedOn(DateFormatter.fromDateTime(completedAt))
          : l10n.taskCompletedTitle,
      note: l10n.taskCompletedLockNote,
      actionLabel: canReopen ? l10n.taskReopen : null,
      onAction: canReopen ? () => _changeStatus(task, reopenColumn) : null,
      loading: _changingStatus,
    );
  }

  static BoardColumnModel? _columnWithSlug(
          List<BoardColumnModel> columns, String slug) =>
      columns.where((c) => c.slug == slug).firstOrNull;

  /// Kolom tujuan "Buka kembali": "incomplete" seperti di web, atau kolom
  /// pertama yang bukan "completed".
  static BoardColumnModel? _reopenColumn(List<BoardColumnModel> columns) =>
      _columnWithSlug(columns, 'incomplete') ??
      columns.where((c) => c.slug != 'completed').firstOrNull;

  /// Pindahkan task ke [column] lewat jalur ubah status yang sama dengan
  /// dropdown status (POST /tasks/{id}/change-status).
  Future<void> _changeStatus(TaskModel task, BoardColumnModel column) async {
    if (_changingStatus) return;
    final provider = context.read<MyTaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final fallback = AppLocalizations.of(context).taskStatusChangeFailed;
    setState(() => _changingStatus = true);
    HapticFeedback.mediumImpact();

    final (ok, err) = await provider.updateTaskStatus(task.id, column.id);
    if (!mounted) return;
    setState(() => _changingStatus = false);
    if (ok) return;

    messenger.showSnackBar(SnackBar(
      content: Text(err ?? fallback),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ));
    // Server menolak menyelesaikan: data syarat mungkin sudah berubah.
    if (column.slug == 'completed') {
      provider.refreshCompletionRequirements(task);
    }
  }

  /// Buka detail task dependensi; setelah kembali, muat ulang task ini karena
  /// provider sempat memegang task dependensi sebagai task aktif.
  Future<void> _openDependency(TaskModel task) async {
    final provider = context.read<MyTaskProvider>();
    final dependency = provider.dependencyOf(task);
    if (dependency == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: provider,
          child: TaskDetailScreen(
            taskId: dependency.id,
            initialTask: dependency,
          ),
        ),
      ),
    );
    if (!mounted) return;
    provider.fetchTaskDetail(widget.taskId);
  }

  Widget _buildHeading(TaskModel task, bool isDark) {
    return Text(
      task.heading,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white : AppColors.textPrimary,
        height: 1.3,
        decoration:
            task.isCompleted ? TextDecoration.lineThrough : null,
        decorationColor: AppColors.textDisabled,
      ),
    );
  }

  Widget _buildBadges(BuildContext context, TaskModel task, Color priorityColor,
      {required Widget status}) {
    final l10n = AppLocalizations.of(context);
    final priorityLabel = switch (task.priority.toLowerCase()) {
      'low' => l10n.priorityLow,
      'medium' => l10n.priorityMedium,
      'high' => l10n.priorityHigh,
      _ => PriorityUtils.labelOf(task.priority),
    };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        status,
        TaskDetailBadge(
          label: priorityLabel,
          color: priorityColor,
          icon: PriorityUtils.iconOf(task.priority),
        ),
        if (task.projectName != null)
          TaskDetailBadge(
            label: task.projectName!,
            color: AppColors.primary,
            icon: Icons.folder_rounded,
          ),
        if (task.categoryName != null)
          TaskDetailBadge(
            label: task.categoryName!,
            color: AppColors.teal,
            icon: Icons.category_rounded,
          ),
        ...task.labels.map((label) => TaskDetailBadge(
              label: label.labelName,
              color: _parseHexColor(label.color),
              icon: Icons.sell_rounded,
            )),
        if (task.isPrivate)
          TaskDetailBadge(
            label: l10n.taskIsPrivate,
            color: AppGlass.of(context).ink2,
            icon: Icons.lock_rounded,
          ),
        if (task.billable)
          TaskDetailBadge(
            label: l10n.taskIsBillable,
            color: const Color(0xFF4CAF50),
            icon: Icons.attach_money_rounded,
          ),
      ],
    );
  }

  Widget _buildInfoSection(BuildContext context, TaskModel task, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[];

    void addRow(Widget row) {
      if (rows.isNotEmpty) rows.add(const Divider(height: 1, indent: 44));
      rows.add(row);
    }

    if (task.startDateTime != null) {
      addRow(TaskInfoRow(
        icon: Icons.play_circle_outline_rounded,
        label: l10n.taskStart,
        value: DateFormatter.fromDateTime(task.startDateTime!),
        isDark: isDark,
      ));
    }
    if (task.dueDateTime != null) {
      addRow(TaskInfoRow(
        icon: Icons.event_rounded,
        label: l10n.taskDeadline,
        value: DateFormatter.fromDateTime(task.dueDateTime!),
        isDark: isDark,
        // Tugas yang sudah selesai tidak lagi ditandai "Hari ini" (isOverdue sudah
        // mengecualikannya sendiri) — sama dengan kartu tugas.
        valueColor: task.isDueToday && !task.isCompleted
            ? const Color(0xFFF57C00)
            : task.isOverdue
                ? AppColors.error
                : null,
        trailing: task.isDueToday && !task.isCompleted
            ? const TaskTodayBadge()
            : task.isOverdue
                ? const TaskOverdueBadge()
                : null,
      ));
    }
    if ((task.estimateHours ?? 0) > 0 || (task.estimateMinutes ?? 0) > 0) {
      final h = task.estimateHours ?? 0;
      final m = task.estimateMinutes ?? 0;
      final estimate = [
        if (h > 0) l10n.taskEstimateHours(h),
        if (m > 0) l10n.taskEstimateMinutes(m),
      ].join(' ');
      addRow(TaskInfoRow(
        icon: Icons.timer_outlined,
        label: l10n.taskEstimate,
        value: estimate,
        isDark: isDark,
      ));
    }
    if (task.milestoneName != null) {
      addRow(TaskInfoRow(
        icon: Icons.flag_outlined,
        label: l10n.taskMilestone,
        value: task.milestoneName!,
        isDark: isDark,
      ));
    }
    if (task.createdAt != null) {
      addRow(TaskInfoRow(
        icon: Icons.history_rounded,
        label: l10n.taskCreatedAt,
        value: DateFormatter.fromDateTime(task.createdAt!),
        isDark: isDark,
      ));
    }
    if (task.isCompleted && task.completedAt != null) {
      addRow(TaskInfoRow(
        icon: Icons.check_circle_rounded,
        label: l10n.taskCompletedAt,
        value: DateFormatter.fromDateTime(task.completedAt!),
        isDark: isDark,
        valueColor: task.isCompletedOnTime ? AppColors.success : const Color(0xFFF57C00),
        trailing: task.isCompletedOnTime
            ? TaskStatusBadge(label: l10n.taskCompletedOnTime, color: AppColors.success)
            : task.isCompletedLate
                ? TaskStatusBadge(label: l10n.taskCompletedLate, color: const Color(0xFFF57C00))
                : null,
      ));
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return GlassSurface(
      borderRadius: BorderRadius.circular(14),
      child: Column(children: rows),
    );
  }

  Widget _buildDescription(BuildContext context, TaskModel task, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TaskSectionLabel(label: l10n.taskDescription, isDark: isDark),
        const SizedBox(height: 8),
        GlassSurface(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          borderRadius: BorderRadius.circular(14),
          child: HtmlText(
            task.description!,
            linkColor: isDark ? AppColors.primaryLight : AppColors.primary,
            style: TextStyle(
              fontSize: 14,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.82)
                  : AppColors.textPrimary,
              height: 1.65,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMembers(BuildContext context, TaskModel task, bool isDark) {
    final divColor = AppGlass.of(context).sep;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: icon + label + count badge
        Row(
          children: [
            Icon(Icons.people_outline_rounded,
                size: 15, color: AppGlass.of(context).ink2),
            const SizedBox(width: 6),
            Text(
              AppLocalizations.of(context).taskMembers,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.7)
                    : AppGlass.of(context).ink2,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${task.members.length}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppGlass.of(context).chipInk(AppColors.primary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Card list
        GlassSurface(
          borderRadius: BorderRadius.circular(14),
          child: Column(
            children: task.members.asMap().entries.map((entry) {
              final i = entry.key;
              final m = entry.value;
              return Column(
                children: [
                  if (i > 0) Divider(height: 1, color: divColor),
                  TaskMemberTile(member: m, isDark: isDark),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Future<void> _submitComment(
      BuildContext context, MyTaskProvider provider, int taskId) async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.addComment(taskId, text);
    if (ok) {
      _commentCtrl.clear();
      setState(() => _showCommentInput = false);
      _commentFocus.unfocus();
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.taskCommentAdded),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
    } else {
      messenger.showSnackBar(SnackBar(
        content: Text(provider.actionError ?? l10n.taskCommentFailed),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _submitNote(
      BuildContext context, MyTaskProvider provider, int taskId) async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty || provider.isSubmittingNote) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.addTaskNote(taskId, text);
    if (!mounted) return;
    if (ok) {
      _noteCtrl.clear();
      setState(() => _showNoteInput = false);
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.taskNoteAdded),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
    } else {
      messenger.showSnackBar(SnackBar(
        content: Text(provider.actionError ?? l10n.taskNoteFailed),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Status badge — styled like TaskDetailBadge, dropdown on tap
// ─────────────────────────────────────────────────────────────────────────────

class _StatusDropdownBadge extends StatefulWidget {
  final TaskModel task;
  final List<BoardColumnModel> columns;
  final MyTaskProvider provider;
  final bool canChange;

  const _StatusDropdownBadge({
    required this.task,
    required this.columns,
    required this.provider,
    required this.canChange,
  });

  @override
  State<_StatusDropdownBadge> createState() => _StatusDropdownBadgeState();
}

class _StatusDropdownBadgeState extends State<_StatusDropdownBadge> {
  bool _loading = false;

  Future<void> _select(int colId) async {
    if (colId == widget.task.boardColumnId || _loading) return;
    setState(() => _loading = true);
    HapticFeedback.mediumImpact();

    final (ok, err) = await widget.provider.updateTaskStatus(widget.task.id, colId);
    if (!mounted) return;
    setState(() => _loading = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ?? AppLocalizations.of(context).taskStatusChangeFailed),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
    }
  }

  Future<void> _openDropdown(BuildContext ctx) async {
    if (_loading || widget.columns.isEmpty) return;
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null) return;
    final overlay = Overlay.of(ctx).context.findRenderObject() as RenderBox;
    final pos = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    final selected = await showMenu<int>(
      context: ctx,
      position: pos,
      color: AppGlass.of(context).menu,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: AppGlass.of(context).sep,
        ),
      ),
      items: widget.columns.map((col) {
        final isActive = col.id == widget.task.boardColumnId;
        final color = PriorityUtils.statusColorOf(col.slug);
        return PopupMenuItem<int>(
          value: col.id,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            children: [
              Container(
                width: 8, height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: isActive
                      ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4)]
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  PriorityUtils.columnLabel(col.name),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                    color: isActive
                        ? (isDark ? Colors.white : AppColors.textPrimary)
                        : (isDark ? Colors.white70 : AppColors.textSecondary),
                  ),
                ),
              ),
              if (isActive)
                Icon(Icons.check_rounded, size: 16, color: color),
            ],
          ),
        );
      }).toList(),
    );

    if (selected != null) _select(selected);
  }

  @override
  Widget build(BuildContext context) {
    // Fallback: look up name from loaded boardColumns if task doesn't have it
    final fallbackCol = widget.task.boardColumnId != null
        ? widget.columns.where((c) => c.id == widget.task.boardColumnId).firstOrNull
        : null;
    final slug = widget.task.boardColumnSlug ?? fallbackCol?.slug;
    final color = PriorityUtils.statusColorOf(slug);
    final name = PriorityUtils.columnLabel(widget.task.boardColumnName ?? fallbackCol?.name ?? '—');
    final tappable = widget.canChange && widget.columns.isNotEmpty;
    final glass = AppGlass.of(context);

    // Kapsul header (compact) berwarna status board; panah = bisa diubah.
    return CapsuleKey(
      icon: Icons.radio_button_checked_rounded,
      label: name,
      compact: true,
      loading: _loading,
      colors: CapsuleColors(
        ink: glass.chipInk(color),
        fill: color.withValues(alpha: glass.isDark ? 0.16 : 0.12),
        edge: color.withValues(alpha: glass.isDark ? 0.36 : 0.32),
      ),
      trailingIcon: tappable ? Icons.keyboard_arrow_down_rounded : null,
      onPressed: tappable ? () => _openDropdown(context) : null,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Files Tab
// ─────────────────────────────────────────────────────────────────────────────
class _FilesTab extends StatefulWidget {
  final int taskId;
  final bool isDark;
  final ScrollController scrollCtrl;

  const _FilesTab({
    required this.taskId,
    required this.isDark,
    required this.scrollCtrl,
  });

  @override
  State<_FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends State<_FilesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static bool _debugFilesSheetFired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MyTaskProvider>().fetchTaskFiles(widget.taskId);
    });
    final debugFilesSheet = aglDebugEnv['AGLIFT_FILES_SHEET'];
    if (!_debugFilesSheetFired && (debugFilesSheet == 'add' || debugFilesSheet == 'link')) {
      _debugFilesSheetFired = true;
      Future.delayed(const Duration(milliseconds: 3000), () {
        if (!mounted) return;
        if (debugFilesSheet == 'link') {
          _showAddLinkSheet();
        } else {
          _showAddSheet();
        }
      });
    }
  }

  Future<void> _confirmDelete(TaskFileModel file) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: AppGlass.of(context).dialog,
        title: Text(
          l10n.delete,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: widget.isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        content: Text(
          l10n.filesDeleteConfirm,
          style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel,
                style: TextStyle(color: AppGlass.of(context).ink2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete,
                style: TextStyle(color: AppGlass.of(context).textInk(AppColors.error))),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final provider = context.read<MyTaskProvider>();
    // ignore: use_build_context_synchronously
    final messenger = ScaffoldMessenger.of(context);
    // ignore: use_build_context_synchronously
    final l10nAfter = AppLocalizations.of(context);
    final (ok, err) = await provider.deleteTaskFile(widget.taskId, file.id);
    if (!ok) {
      messenger.showSnackBar(SnackBar(
        content: Text(err ?? l10nAfter.filesErrorDelete),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  void _showAddLinkSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddExternalLinkSheet(
        isDark: widget.isDark,
        taskId: widget.taskId,
      ),
    );
  }

  Future<void> _showAddSheet() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddTaskFileSheet(
        isDark: widget.isDark,
        taskId: widget.taskId,
      ),
    );
    if (result == 'external_link' && mounted) {
      // ignore: use_build_context_synchronously
      _showAddLinkSheet();
    }
  }

  Future<void> _openFile(TaskFileModel file) async {
    if (!file.isOpenable) return;
    if (file.isExternalLink) {
      final uri = Uri.tryParse(file.externalLink!);
      if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    final provider = context.read<MyTaskProvider>();
    final localPath = await provider.downloadFile(file.fileUrl!, file.filename);
    if (!mounted) return;
    if (localPath == null) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        // ignore: use_build_context_synchronously
        content: Text(AppLocalizations.of(context).filesOpenError),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    await OpenFilex.open(localPath);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;

    return Consumer<MyTaskProvider>(
      builder: (context, provider, _) {
        final files = provider.filesFor(widget.taskId);
        final isLoading = provider.isLoadingFilesFor(widget.taskId) && files.isEmpty;

        if (isLoading) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final isUploading = provider.isUploadingFilesFor(widget.taskId);
        final locked = provider.isTaskLocked(widget.taskId);
        final access = AccessRules.of(context);
        final canViewFiles = access.canViewTaskFiles;
        final canAddFiles = access.canAddTaskFiles(provider.taskFor(widget.taskId)) && !locked;
        final fileError = canViewFiles ? provider.fileErrorFor(widget.taskId) : l10n.accessDenied;

        return Stack(
          children: [
            files.isEmpty || !canViewFiles
                ? CenteredRefreshIndicator(
                    onRefresh: () => provider.fetchTaskFiles(widget.taskId),
                    child: LayoutBuilder(
                      builder: (context, constraints) => ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: constraints.maxHeight,
                            child: fileError != null
                                ? _FilesErrorState(
                                    message: fileError,
                                    l10n: l10n,
                                    onRetry: canViewFiles
                                        ? () => provider.fetchTaskFiles(widget.taskId)
                                        : null,
                                  )
                                : _FilesEmptyState(
                                    isDark: isDark,
                                    l10n: l10n,
                                    locked: locked,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  )
                : CenteredRefreshIndicator(
                    onRefresh: () =>
                        provider.fetchTaskFiles(widget.taskId),
                    child: ListView.separated(
                      controller: widget.scrollCtrl,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(16, isUploading ? 52 : 16, 16, MediaQuery.of(context).padding.bottom + 96),
                      // Task selesai: chip kunci di atas daftar (tanpa tombol tambah)
                      itemCount: files.length + (locked ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        if (locked && index == 0) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: LockedHint(label: l10n.taskLockedHint),
                          );
                        }
                        final file = files[locked ? index - 1 : index];
                        return _FileCard(
                          file: file,
                          taskId: widget.taskId,
                          isDark: isDark,
                          l10n: l10n,
                          onDelete: !locked && access.canDeleteTaskFile(file.uploadedBy?.id)
                              ? () => _confirmDelete(file)
                              : null,
                          onTap: file.isOpenable ? () => _openFile(file) : null,
                        );
                      },
                    ),
                  ),
            if (isUploading)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  color: AppColors.primary.withValues(alpha: 0.08),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l10n.filesUploading,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppGlass.of(context).textInk(AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (canAddFiles)
              Positioned(
                right: 16,
                bottom: MediaQuery.of(context).padding.bottom + 16,
                child: FloatingActionButton.extended(
                  heroTag: 'fab_add_attachment',
                  onPressed: _showAddSheet,
                  backgroundColor: AppColors.primary,
                  icon: const Icon(Icons.add_rounded,
                      color: Colors.white, size: 20),
                  label: Text(
                    l10n.filesAddAttachment,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty state
// ─────────────────────────────────────────────────────────────────────────────
class _FilesEmptyState extends StatelessWidget {
  final bool isDark;
  final AppLocalizations l10n;
  final bool locked;

  const _FilesEmptyState({
    required this.isDark,
    required this.l10n,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.attach_file_rounded,
              size: 52,
              color: isDark ? Colors.white24 : AppColors.grey400,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.filesEmpty,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white54 : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            // Task selesai: tidak bisa melampirkan — chip kunci sebagai ganti
            if (locked)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: LockedHint(label: l10n.taskLockedHint),
              )
            else
              Text(
                l10n.filesEmptyDesc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppGlass.of(context).ink2,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilesErrorState extends StatelessWidget {
  final String message;
  final AppLocalizations l10n;
  final VoidCallback? onRetry;

  const _FilesErrorState({
    required this.message,
    required this.l10n,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(onRetry == null ? Icons.lock_outline_rounded : Icons.cloud_off_rounded,
                size: 48, color: AppColors.textDisabled),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, color: AppGlass.of(context).ink2),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: onRetry,
                icon: Icon(Icons.refresh_rounded,
                    size: 16, color: AppGlass.of(context).accentInk(AppColors.primary)),
                label: Text(l10n.retry,
                    style: TextStyle(color: AppGlass.of(context).accentInk(AppColors.primary))),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// File card
// ─────────────────────────────────────────────────────────────────────────────
class _FileCard extends StatefulWidget {
  final TaskFileModel file;
  final int taskId;
  final bool isDark;
  final AppLocalizations l10n;
  final VoidCallback? onDelete;
  final Future<void> Function()? onTap;

  const _FileCard({
    required this.file,
    required this.taskId,
    required this.isDark,
    required this.l10n,
    this.onDelete,
    this.onTap,
  });

  @override
  State<_FileCard> createState() => _FileCardState();
}

class _FileCardState extends State<_FileCard> {
  bool _isLoading = false;

  static const _extColors = {
    'pdf': Color(0xFFE53935),
    'doc': Color(0xFF1565C0),
    'docx': Color(0xFF1565C0),
    'xls': Color(0xFF2E7D32),
    'xlsx': Color(0xFF2E7D32),
    'ppt': Color(0xFFE64A19),
    'pptx': Color(0xFFE64A19),
    'jpg': Color(0xFF00897B),
    'jpeg': Color(0xFF00897B),
    'png': Color(0xFF00897B),
    'gif': Color(0xFF00897B),
    'webp': Color(0xFF00897B),
    'zip': Color(0xFF6A1B9A),
    'rar': Color(0xFF6A1B9A),
    'mp4': Color(0xFFAD1457),
    'mp3': Color(0xFFAD1457),
    'txt': Color(0xFF546E7A),
  };

  // Pure external link = no actual file (no extension). Synology uploads have extension.
  bool get _isPureExternalLink =>
      widget.file.isExternalLink && widget.file.fileExtension.isEmpty;

  Color get _iconColor {
    if (_isPureExternalLink) return AppColors.info;
    if (widget.file.isQueued) return AppColors.warning;
    if (widget.file.isFailed) return AppColors.error;
    return _extColors[widget.file.fileExtension] ?? AppGlass.of(context).ink2;
  }

  IconData get _icon {
    if (_isPureExternalLink) return Icons.link_rounded;
    final ext = widget.file.fileExtension;
    if (ext == 'pdf') return Icons.picture_as_pdf_rounded;
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) return Icons.image_rounded;
    if (['mp4', 'mov', 'avi'].contains(ext)) return Icons.videocam_rounded;
    if (['mp3', 'wav', 'aac'].contains(ext)) return Icons.audiotrack_rounded;
    if (['zip', 'rar', '7z'].contains(ext)) return Icons.folder_zip_rounded;
    if (['doc', 'docx'].contains(ext)) return Icons.description_rounded;
    if (['xls', 'xlsx'].contains(ext)) return Icons.table_chart_rounded;
    if (['ppt', 'pptx'].contains(ext)) return Icons.slideshow_rounded;
    return Icons.insert_drive_file_rounded;
  }

  Future<void> _handleTap() async {
    if (widget.onTap == null || _isLoading) return;
    setState(() => _isLoading = true);
    try {
      await widget.onTap!();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    final isDark = widget.isDark;
    final l10n = widget.l10n;
    final iconColor = _iconColor;

    final card = GlassSurface(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      borderRadius: BorderRadius.circular(12),
      outline: file.isFailed ? AppColors.error.withValues(alpha: 0.35) : null,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: file.isQueued
                ? Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: iconColor,
                      ),
                    ),
                  )
                : Icon(_icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        file.displayName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: file.isQueued
                              ? AppGlass.of(context).ink2
                              : isDark
                                  ? Colors.white
                                  : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Extension / type badge di kanan nama file
                    if (file.isSuccess) ...[
                      const SizedBox(width: 6),
                      _FileBadge(
                        label: file.fileExtension.isNotEmpty
                            ? file.fileExtension.toUpperCase()
                            : 'LINK',
                        color: iconColor,
                      ),
                    ],
                    if (file.isQueued)
                      _FileBadge(label: l10n.filesStatusQueued, color: AppColors.warning),
                    if (file.isFailed)
                      _FileBadge(label: l10n.filesStatusFailed, color: AppColors.error),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: AppColors.textDisabled,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (file.displaySize.isNotEmpty) file.displaySize,
                    if (file.uploadedBy != null) file.uploadedBy!.name,
                    if (file.createdAt != null)
                      DateFormatter.relativeFromDateTime(file.createdAt),
                  ].join(' · '),
                  style: TextStyle(fontSize: 11, color: AppGlass.of(context).ink2),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (file.description != null && file.description!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    file.description!,
                    style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (widget.onDelete != null)
            IconButton(
              icon: Icon(Icons.delete_outline_rounded,
                  size: 18, color: AppGlass.of(context).accentInk(AppColors.error)),
              onPressed: widget.onDelete,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );

    if (widget.onTap == null) return card;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isLoading ? null : _handleTap,
        borderRadius: BorderRadius.circular(12),
        child: card,
      ),
    );
  }
}

class _FileBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _FileBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppGlass.of(context).chipInk(color),
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Add External Link bottom sheet
// ─────────────────────────────────────────────────────────────────────────────
class _AddExternalLinkSheet extends StatefulWidget {
  final bool isDark;
  final int taskId;

  const _AddExternalLinkSheet({
    required this.isDark,
    required this.taskId,
  });

  @override
  State<_AddExternalLinkSheet> createState() =>
      _AddExternalLinkSheetState();
}

class _AddExternalLinkSheetState extends State<_AddExternalLinkSheet> {
  final _urlCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final url = _urlCtrl.text.trim();
    final name = _nameCtrl.text.trim();

    if (url.isEmpty) {
      setState(() => _error = l10n.filesValidationUrl);
      return;
    }
    if (name.isEmpty) {
      setState(() => _error = l10n.filesValidationName);
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
    });

    final provider = context.read<MyTaskProvider>();
    final (ok, err) = await provider.addExternalLink(
      widget.taskId,
      url: url,
      name: name,
      description: _descCtrl.text.trim(),
    );

    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        _isBusy = false;
        _error = err ?? AppLocalizations.of(context).filesErrorAddLink;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSurface(
        fill: AppGlass.of(context).sheet,
        blur: 30,
        elevated: false,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        padding: EdgeInsets.fromLTRB(20, 16, 20, 28 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : AppColors.grey200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.filesAddLink,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _SheetField(
              label: l10n.filesLinkUrl,
              hint: l10n.filesLinkUrlHint,
              controller: _urlCtrl,
              isDark: isDark,
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 12),
            _SheetField(
              label: l10n.filesLinkName,
              hint: l10n.filesLinkNameHint,
              controller: _nameCtrl,
              isDark: isDark,
              capitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            _SheetField(
              label: l10n.filesDescription,
              hint: l10n.filesDescriptionHint,
              controller: _descCtrl,
              isDark: isDark,
              maxLines: 2,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppGlass.of(context).chipInk(AppColors.error))),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isBusy ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  disabledBackgroundColor:
                      AppColors.primary.withValues(alpha: 0.5),
                ),
                child: _isBusy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        l10n.save,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Add Attachment bottom sheet (Gallery / Files / External Link)
// ─────────────────────────────────────────────────────────────────────────────
class _AddTaskFileSheet extends StatefulWidget {
  final bool isDark;
  final int taskId;

  const _AddTaskFileSheet({required this.isDark, required this.taskId});

  @override
  State<_AddTaskFileSheet> createState() => _AddTaskFileSheetState();
}

class _AddTaskFileSheetState extends State<_AddTaskFileSheet> {
  bool _isUploading = false;
  String? _error;

  Future<void> _pick(FileType type) async {
    final result = await FilePicker.pickFiles(
      type: type,
      // Gallery keeps file_picker 8.x's default compression (quality 30);
      // v10+ defaults to 0 = original file.
      compressionQuality: type == FileType.image ? 30 : 0,
    );
    if (result.isEmpty || !mounted) return;

    final files = result
        .where((f) => f.path != null)
        .map((f) => (path: f.path!, name: f.name))
        .toList();
    if (files.isEmpty) return;

    setState(() {
      _isUploading = true;
      _error = null;
    });

    final provider = context.read<MyTaskProvider>();
    final (success, total, err) =
        await provider.uploadTaskFiles(widget.taskId, files);

    if (!mounted) return;
    if (err != null) {
      setState(() {
        _isUploading = false;
        _error = err;
      });
      return;
    }
    // ignore: use_build_context_synchronously
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      // ignore: use_build_context_synchronously
      content: Text(AppLocalizations.of(context).filesUploadSuccess(success, total)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;

    return GlassSurface(
      fill: AppGlass.of(context).sheet,
      blur: 30,
      elevated: false,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 28 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : AppColors.grey200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.filesAddAttachment,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          if (_isUploading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    l10n.filesUploading,
                    style: TextStyle(
                        fontSize: 14, color: AppGlass.of(context).ink2),
                  ),
                ],
              ),
            )
          else ...[
            _PickOption(
              icon: Icons.photo_library_rounded,
              label: l10n.filesPickGallery,
              desc: l10n.filesPickGalleryDesc,
              isDark: isDark,
              onTap: () => _pick(FileType.image),
            ),
            const SizedBox(height: 8),
            _PickOption(
              icon: Icons.folder_rounded,
              label: l10n.filesPickFiles,
              desc: l10n.filesPickFilesDesc,
              isDark: isDark,
              onTap: () => _pick(FileType.any),
            ),
            const SizedBox(height: 8),
            _PickOption(
              icon: Icons.link_rounded,
              label: l10n.filesAddLinkExt,
              desc: l10n.filesAddLinkExtDesc,
              isDark: isDark,
              onTap: () => Navigator.pop(context, 'external_link'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(
                  fontSize: 12,
                  color: AppGlass.of(context).chipInk(AppColors.error)),
            ),
          ],
        ],
      ),
    );
  }
}

class _PickOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String desc;
  final bool isDark;
  final VoidCallback onTap;

  const _PickOption({
    required this.icon,
    required this.label,
    required this.desc,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.05)
          : AppColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon,
                    size: 20,
                    color: AppGlass.of(context).accentInk(AppColors.primary)),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: TextStyle(
                        fontSize: 12, color: AppGlass.of(context).ink2),
                  ),
                ],
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.3)
                    : AppGlass.of(context).ink2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool isDark;
  final int maxLines;
  final TextInputType keyboardType;
  final TextCapitalization capitalization;

  const _SheetField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.isDark,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
    this.capitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppGlass.of(context).ink2,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          minLines: 1,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          style: TextStyle(
            fontSize: 14,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
            filled: true,
            fillColor: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : AppColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
          ),
        ),
      ],
    );
  }
}