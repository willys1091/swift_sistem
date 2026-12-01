import 'package:sistem_aglift/debug_env.dart';
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/core/services/api_service.dart';
import 'package:sistem_aglift/core/services/storage_service.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/my_task/models/sub_task_model.dart';
import 'package:sistem_aglift/features/my_task/models/sub_task_order.dart';
import 'package:sistem_aglift/features/my_task/models/task_file_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_member_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_model.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/permission/models/access_rules.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/custom_alert_dialog.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/shared/widgets/html_text.dart';
import 'package:sistem_aglift/shared/widgets/locked_hint.dart';

part 'sub_task_section_swipe.dart';
part 'sub_task_section_detail.dart';
part 'sub_task_section_create.dart';
part 'sub_task_section_edit.dart';
part 'sub_task_section_tiles.dart';
part 'sub_task_section_files.dart';
part 'sub_task_section_shared.dart';

class SubTaskSection extends StatefulWidget {
  final int taskId;
  final bool isDark;
  final Widget Function(Widget header, Widget body)? builder;

  const SubTaskSection({
    super.key,
    required this.taskId,
    required this.isDark,
    this.builder,
  });

  @override
  State<SubTaskSection> createState() => _SubTaskSectionState();
}

class _SubTaskSectionState extends State<SubTaskSection> {
  static bool _debugCreateFired = false;
  static bool _debugMoveFired = false;
  static bool _debugSheetFired = false;
  static bool _debugCheckFired = false;

  @override
  void initState() {
    super.initState();
    if (!_debugCreateFired && aglDebugEnv['AGLIFT_SUBTASK_ACTION'] == 'create') {
      _debugCreateFired = true;
      Future.delayed(const Duration(milliseconds: 2500), () {
        if (mounted) _showCreateSheet(context, context.read<MyTaskProvider>());
      });
    }
    if (aglDebugEnv['AGLIFT_SUBTASK_EXPAND'] == 'all') {
      Future.delayed(const Duration(milliseconds: 3000), () {
        if (mounted) _expandAll(context.read<MyTaskProvider>().subTasksFor(widget.taskId));
      });
    }
    final debugSheet = aglDebugEnv['AGLIFT_SUBTASK_SHEET']?.split(':');
    if (!_debugSheetFired && debugSheet != null && debugSheet.length == 2) {
      _debugSheetFired = true;
      Future.delayed(const Duration(milliseconds: 3500), () {
        if (!mounted) return;
        final provider = context.read<MyTaskProvider>();
        final id = int.tryParse(debugSheet[1]);
        final sub = provider.subTasksFor(widget.taskId).where((s) => s.id == id).firstOrNull;
        if (sub == null) return;
        if (debugSheet[0] == 'edit') {
          _showEditSheet(context, provider, sub);
          return;
        }
        _showDetailSheet(context, provider, sub);
        if (debugSheet[0] == 'addfile') {
          Future.delayed(const Duration(milliseconds: 1500), () {
            if (!mounted) return;
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => _AddSubTaskFileSheet(
                isDark: widget.isDark,
                taskId: widget.taskId,
                subTaskId: sub.id,
              ),
            );
          });
        }
      });
    }
    final debugMove = aglDebugEnv['AGLIFT_SUBTASK_MOVE']?.split(':');
    if (!_debugMoveFired && debugMove != null && debugMove.length == 2) {
      _debugMoveFired = true;
      Future.delayed(const Duration(milliseconds: 4000), () {
        if (!mounted) return;
        context.read<MyTaskProvider>().moveSubTask(
            widget.taskId, int.parse(debugMove[0]), int.parse(debugMove[1]));
      });
    }
    // AGLIFT_SUBTASK_CHECK=<id>[:<kali>]: keputusan yang sama dengan tap
    // kotak status di daftar (terkunci sub-item -> penjelasan, selain itu
    // dibalik), mulai 5 dtk lalu tiap 1,8 dtk.
    final debugCheck = aglDebugEnv['AGLIFT_SUBTASK_CHECK']?.split(':');
    final debugCheckId = int.tryParse(debugCheck?.first ?? '');
    if (!_debugCheckFired && debugCheckId != null) {
      _debugCheckFired = true;
      final times = debugCheck!.length > 1 ? int.tryParse(debugCheck[1]) ?? 1 : 1;
      for (var i = 0; i < (times < 1 ? 1 : times); i++) {
        Future.delayed(Duration(milliseconds: 5000 + i * 1800), () {
          if (!mounted) return;
          final provider = context.read<MyTaskProvider>();
          final all = provider.subTasksFor(widget.taskId);
          final sub = all.where((s) => s.id == debugCheckId).firstOrNull;
          if (sub == null) return;
          if (provider.isTaskLocked(widget.taskId) ||
              !AccessRules.of(context, listen: false)
                  .canToggleSubTask(provider.taskFor(widget.taskId), sub)) {
            return;
          }
          if (SubTaskTree.of(all).hasIncompleteDescendant(sub.id)) {
            _showSubTaskChildrenHint(context);
          } else {
            _toggleSubTaskFromTile(context, widget.taskId, sub);
          }
        });
      }
    }
  }

  // Persist expand state across screen remounts (keyed by taskId)
  static final Map<int, Set<int>> _persistedExpanded = {};
  Set<int> get _expandedSubTaskIds =>
      _persistedExpanded.putIfAbsent(widget.taskId, () => {});

  // Filter: 0=all, 1=active, 2=completed
  int _filter = 0;

  // Guard: prevent multiple sheets from opening simultaneously
  bool _isShowingSheet = false;

  // Background file pre-fetch — track which subtask IDs we've already kicked off
  final Set<int> _filesFetchTriggered = {};

  // Drag & drop state — subtask hanya bisa dipindah di antara saudaranya
  // (induk sama, di semua level); anak-anaknya ikut.
  SubTaskModel? _dragging;
  String? _hoverGapKey; // '${parentId ?? 'root'}_$index' per kelompok saudara
  double? _dragY;
  Timer? _autoScrollTimer;

  static const int _maxDepth = 5; // Safety cap for recursive rendering

  /// Recursively remove [parentId] and all its descendants from expanded set.
  void _removeExpandedDescendants(int parentId, List<SubTaskModel> all,
      [Set<int>? seen]) {
    final visited = seen ?? <int>{};
    if (!visited.add(parentId)) return;
    _expandedSubTaskIds.remove(parentId);
    for (final child in all.where((s) => s.reffId == parentId)) {
      _removeExpandedDescendants(child.id, all, visited);
    }
  }

  void _toggleExpand(int subTaskId, List<SubTaskModel> all) {
    setState(() {
      if (_expandedSubTaskIds.contains(subTaskId)) {
        // Collapsing — auto-collapse all children too
        _removeExpandedDescendants(subTaskId, all);
      } else {
        _expandedSubTaskIds.add(subTaskId);
      }
    });
  }

  /// Returns all subtask IDs that have at least one child.
  Set<int> _allParentIds(List<SubTaskModel> all) {
    final childReffIds = all
        .where((s) => s.reffId != null)
        .map((s) => s.reffId!)
        .toSet();
    return all.map((s) => s.id).where(childReffIds.contains).toSet();
  }

  void _expandAll(List<SubTaskModel> all) {
    setState(() {
      _expandedSubTaskIds.addAll(_allParentIds(all));
    });
  }

  void _collapseAll() {
    setState(() {
      _expandedSubTaskIds.clear();
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    super.dispose();
  }

  // ── Auto-scroll saat drag mendekati tepi layar ────────────────────────────
  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;

    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || _dragY == null || _dragging == null) {
        _autoScrollTimer?.cancel();
        return;
      }
      final pos = scrollable.position;
      final screenH = MediaQuery.of(context).size.height;
      const zone = 80.0; // jarak dari tepi untuk trigger auto-scroll (px)
      const speed = 7.0; // kecepatan scroll per frame (px)

      if (_dragY! < zone && pos.pixels > pos.minScrollExtent) {
        final next = (pos.pixels - speed).clamp(pos.minScrollExtent, pos.maxScrollExtent);
        pos.jumpTo(next);
      } else if (_dragY! > screenH - zone && pos.pixels < pos.maxScrollExtent) {
        final next = (pos.pixels + speed).clamp(pos.minScrollExtent, pos.maxScrollExtent);
        pos.jumpTo(next);
      }
    });
  }

  // ── Create subtask sheet (title + optional members) ──────────────────────
  Future<void> _showCreateSheet(
    BuildContext context,
    MyTaskProvider provider, {
    int? reffId,
  }) async {
    if (_isShowingSheet) return;
    _isShowingSheet = true;

    // Kick off the API call BEFORE showing the modal so it runs concurrently
    // with the sheet's open animation instead of waiting until initState.
    final usersFuture = provider.fetchSubTaskAvailableUsers(widget.taskId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      // StatefulWidget owns the controllers → dispose() runs after exit
      // animation, never while the sheet is still visible.
      builder: (_) => GlassSurface(
        fill: AppGlass.of(context).sheet,
        blur: 30,
        elevated: false,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: _CreateSubTaskSheet(
          taskId: widget.taskId,
          isDark: widget.isDark,
          reffId: reffId,
          provider: provider,
          usersFuture: usersFuture,
        ),
      ),
    );

    _isShowingSheet = false;
  }

  // ── Detail sheet ─────────────────────────────────────────────────────────
  Future<void> _showDetailSheet(
    BuildContext context,
    MyTaskProvider provider,
    SubTaskModel sub,
  ) async {
    if (_isShowingSheet) return;
    _isShowingSheet = true;

    // Sheet returns 'edit' string when user taps the edit button inside.
    // We capture it here so we can open the edit sheet AFTER the detail sheet
    // has fully closed (and _isShowingSheet reset), avoiding the race condition
    // where _showEditSheet would see _isShowingSheet == true and early-return.
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SubTaskDetailSheet(
        subTask: sub,
        taskId: widget.taskId,
        isDark: widget.isDark,
        provider: provider,
      ),
    );

    _isShowingSheet = false;

    if (result == 'edit' && mounted) {
      // ignore: use_build_context_synchronously
      await _showEditSheet(context, provider, sub);
    }
  }

  // ── Edit / Delete sheets ──────────────────────────────────────────────────
  Future<void> _showEditSheet(
    BuildContext context,
    MyTaskProvider provider,
    SubTaskModel sub,
  ) async {
    if (_isShowingSheet) return;
    _isShowingSheet = true;

    final usersFuture = provider.fetchSubTaskAvailableUsers(widget.taskId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => GlassSurface(
        fill: AppGlass.of(context).sheet,
        blur: 30,
        elevated: false,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: _EditSubTaskSheet(
          taskId: widget.taskId,
          isDark: widget.isDark,
          subTask: sub,
          provider: provider,
          usersFuture: usersFuture,
        ),
      ),
    );

    _isShowingSheet = false;
  }

  // ignore: unused_element
  Future<void> _showOptions(
    BuildContext context,
    MyTaskProvider provider,
    SubTaskModel sub,
  ) async {
    if (_isShowingSheet) return;
    _isShowingSheet = true;

    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppGlass.of(context).sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textDisabled,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(Icons.edit_outlined,
                  color: AppGlass.of(context).accentInk(AppColors.primary)),
              title: Text(
                l10n.subTaskEdit,
                style: TextStyle(
                  color: widget.isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showEditSheet(context, provider, sub);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.error),
              title: Text(
                l10n.subTaskDelete,
                style: const TextStyle(color: AppColors.error),
              ),
              onTap: () {
                Navigator.pop(ctx);
                showDialog<void>(
                  context: context,
                  builder: (_) => CustomAlertDialog(
                    title: l10n.subTaskDelete,
                    message: l10n.subTaskDeleteConfirm(sub.title),
                    onConfirm: () => provider.deleteSubTask(
                      widget.taskId,
                      sub.id,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    _isShowingSheet = false;
  }

  /// Horizontal indent (px) for a subtask at [depth] (0 = level teratas).
  double _indentFor(int depth) => 14.0 + depth * 20.0;

  /// Kelompok saudara [group] boleh diurutkan ulang: task belum selesai,
  /// tanpa filter, lebih dari satu saudara, dan user boleh mengedit setiap
  /// saudara (server hanya menyimpan urutan baris yang boleh diedit user).
  bool _canReorder(List<SubTaskModel> group, TaskModel? task,
          AccessRules access, bool locked) =>
      !locked &&
      _filter == 0 &&
      group.length > 1 &&
      group.every((s) => access.canEditSubTask(task, s));

  Widget _buildDraggableItem(SubTaskModel sub, SubTaskTree tree,
      List<SubTaskModel> all, MyTaskProvider provider,
      {required int depth,
      required bool draggable,
      required bool reserveHandle,
      Widget? footer,
      bool showBorder = true,
      Color? overrideCardColor}) {
    final isBeingDragged = _dragging?.id == sub.id;
    final hasChildren = tree.hasChildren(sub.id);
    final lockedByChildren = tree.hasIncompleteDescendant(sub.id);
    final access = AccessRules.of(context);
    final task = provider.taskFor(widget.taskId);
    final handleSize = depth == 0 ? 18.0 : 16.0;

    // Feedback widget shown while dragging (no interaction needed)
    final feedbackTile = depth == 0
        ? _SubTaskTile(
            subTask: sub,
            taskId: widget.taskId,
            isDark: widget.isDark,
            hasChildren: hasChildren,
            isExpanded: false,
            lockedByChildren: lockedByChildren,
            onToggleExpand: () {},
            onTap: () {},
          )
        : _SubTaskChildTile(
            subTask: sub,
            taskId: widget.taskId,
            isDark: widget.isDark,
            indentLeft: _indentFor(depth),
            hasChildren: hasChildren,
            isExpanded: false,
            lockedByChildren: lockedByChildren,
            onToggleExpand: () {},
            onTap: () {},
          );

    // Feedback width: ikuti lebar layar agar tidak overflow
    final feedbackWidth = MediaQuery.of(context).size.width - 32.0;

    // Ghost stack: tunjukkan children "ikut" saat drag parent
    final ghostCount = tree.childrenOf(sub.id).length.clamp(0, 2);
    final isDark = widget.isDark;
    final ghostColor = Color.alphaBlend(
        AppGlass.of(context).fill, AppGlass.of(context).page);
    final ghostBorder = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : AppColors.grey200;

    Widget feedbackWidget = Material(
      color: ghostColor,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(width: feedbackWidth, child: feedbackTile),
    );

    if (ghostCount > 0) {
      feedbackWidget = Padding(
        // Extra bottom space so ghost cards don't get clipped
        padding: EdgeInsets.only(bottom: ghostCount * 5.0),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Ghost 2 — deepest, most transparent
            if (ghostCount >= 2)
              Positioned(
                left: 8, right: 8, bottom: -(ghostCount * 5.0),
                child: Container(
                  height: 16,
                  decoration: BoxDecoration(
                    color: ghostColor.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ghostBorder.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            // Ghost 1
            Positioned(
              left: 4, right: 4, bottom: -(ghostCount == 1 ? 5.0 : 5.0 * ghostCount - 5),
              child: Container(
                height: 16,
                decoration: BoxDecoration(
                  color: ghostColor.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ghostBorder),
                ),
              ),
            ),
            // Main tile on top
            feedbackWidget,
          ],
        ),
      );
    }

    // The drag handle IS the LongPressDraggable — so only handle triggers drag
    final dragHandleWidget = LongPressDraggable<SubTaskModel>(
      key: ValueKey('lpdrag_${sub.id}'),
      data: sub,
      delay: const Duration(milliseconds: 300),
      onDragStarted: () {
        HapticFeedback.mediumImpact();
        setState(() => _dragging = sub);
        _startAutoScroll();
      },
      onDragUpdate: (details) {
        _dragY = details.globalPosition.dy;
      },
      onDragEnd: (_) {
        _autoScrollTimer?.cancel();
        _autoScrollTimer = null;
        setState(() {
          _dragging = null;
          _hoverGapKey = null;
          _dragY = null;
        });
      },
      // Anchor: pointer selalu di kiri feedback, tidak melampaui tepi layar
      dragAnchorStrategy: (_, ctx, position) {
        final maxLeft = MediaQuery.of(ctx).size.width - feedbackWidth;
        final clampedDx = position.dx.clamp(0.0, maxLeft > 0 ? maxLeft : 0.0);
        return Offset(position.dx - clampedDx, 24.0);
      },
      feedback: feedbackWidget,
      childWhenDragging: Icon(
        Icons.drag_indicator,
        size: handleSize,
        color: widget.isDark
            ? Colors.white.withValues(alpha: 0.1)
            : AppColors.textDisabled.withValues(alpha: 0.15),
      ),
      child: Icon(
        Icons.drag_indicator,
        size: handleSize,
        color: widget.isDark
            ? Colors.white.withValues(alpha: 0.25)
            : AppColors.textDisabled.withValues(alpha: 0.5),
      ),
    );

    // Kelompok yang tidak bisa diurutkan tetap memakai ruang handle supaya
    // indentasi per level sama di seluruh daftar.
    final Widget? handle = draggable
        ? dragHandleWidget
        : reserveHandle
            ? SizedBox(width: handleSize, height: handleSize)
            : null;

    final innerTile = depth == 0
        ? _SubTaskTile(
            subTask: sub,
            taskId: widget.taskId,
            isDark: widget.isDark,
            hasChildren: hasChildren,
            isExpanded: _expandedSubTaskIds.contains(sub.id),
            lockedByChildren: lockedByChildren,
            onToggleExpand: () => _toggleExpand(sub.id, all),
            onTap: () => _showDetailSheet(context, provider, sub),
            dragHandle: handle,
          )
        : _SubTaskChildTile(
            subTask: sub,
            taskId: widget.taskId,
            isDark: widget.isDark,
            indentLeft: _indentFor(depth),
            hasChildren: hasChildren,
            isExpanded: _expandedSubTaskIds.contains(sub.id),
            lockedByChildren: lockedByChildren,
            onToggleExpand: () => _toggleExpand(sub.id, all),
            onTap: () => _showDetailSheet(context, provider, sub),
            dragHandle: handle,
          );

    final l10n = AppLocalizations.of(context);
    final locked    = provider.isTaskLocked(widget.taskId);
    final canEdit   = access.canEditSubTask(task, sub) && !locked;
    final canDelete = access.canDeleteSubTask(task, sub) && !locked;
    final tile = _SwipeActionTile(
      key: ValueKey('swipe_${sub.id}'),
      enabled: _dragging == null,
      cardColor: overrideCardColor ??
          (AppGlass.of(context).fill),
      borderColor: AppGlass.of(context).sep,
      showBorder: showBorder,
      footer: footer,
      onEdit: canEdit ? () => _showEditSheet(context, provider, sub) : null,
      onDelete: canDelete
          ? () async {
              final messenger = ScaffoldMessenger.of(context);
              final confirmed = await CustomAlertDialog.show(
                context,
                title: l10n.subTaskDelete,
                message: l10n.subTaskDeleteConfirm(sub.title),
                confirmLabel: l10n.subTaskDelete,
                cancelLabel: l10n.cancel,
                confirmColor: AppColors.error,
              );
              if (confirmed != true) return;
              final ok = await provider.deleteSubTask(widget.taskId, sub.id);
              if (!ok) _showSubTaskError(messenger, provider, l10n.generalError);
            }
          : null,
      child: innerTile,
    );

    return Opacity(opacity: isBeingDragged ? 0.3 : 1.0, child: tile);
  }

  /// Jatuhkan [dragged] di celah [gap] kelompok saudaranya [group]: cache
  /// berubah dulu (optimistic), lalu urutan kelompok itu disimpan ke server;
  /// gagal → urutan kembali seperti semula + pesan error.
  Future<void> _onDropToGap(SubTaskModel dragged, int gap,
      List<SubTaskModel> group, MyTaskProvider provider) async {
    final from = group.indexWhere((s) => s.id == dragged.id);
    if (from < 0) return;
    final to = SubTaskOrder.indexForGap(from, gap);
    if (to == from) return;
    final messenger = ScaffoldMessenger.of(context);
    final fallback = AppLocalizations.of(context).generalError;
    final ok = await provider.moveSubTask(widget.taskId, dragged.id, to);
    if (!ok) _showSubTaskError(messenger, provider, fallback);
  }

  // ── Celah drop di antara saudara (semua level) ───────────────────────────
  // Hanya menerima subtask dari kelompok saudara yang sama ([group], induk
  // [parentId]); celah kelompok lain tetap diam selama drag.
  Widget _buildGapTarget({
    required int? parentId,
    required int index,
    required List<SubTaskModel> group,
    required int depth,
    required MyTaskProvider provider,
    required Color divColor,
  }) {
    final gapKey = '${parentId ?? 'root'}_$index';
    final isHovered = _hoverGapKey == gapKey;
    final dragging = _dragging;
    final isActive =
        dragging != null && group.any((s) => s.id == dragging.id);
    final indent = _indentFor(depth);

    return DragTarget<SubTaskModel>(
      onWillAcceptWithDetails: (d) {
        final from = group.indexWhere((s) => s.id == d.data.id);
        // Bukan saudara (induk lain) atau posisinya tidak berubah
        if (from < 0 || index == from || index == from + 1) return false;
        setState(() => _hoverGapKey = gapKey);
        return true;
      },
      onLeave: (_) => setState(() => _hoverGapKey = null),
      onAcceptWithDetails: (d) {
        setState(() => _hoverGapKey = null);
        _onDropToGap(d.data, index, group, provider);
      },
      builder: (_, _, _) {
        if (parentId == null) {
          if (!isActive) {
            // Normal: thin 1px divider
            return SizedBox(
              height: 10,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: isHovered ? 3 : 1,
                  color: isHovered
                      ? AppColors.primary.withValues(alpha: 0.6)
                      : divColor,
                ),
              ),
            );
          }
          // Drag active — invisible until hover, smooth transition
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: isHovered ? 40 : 28,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: isHovered ? 1.0 : 0.0,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.38),
                    width: 1,
                  ),
                ),
                child: Center(
                  child: Container(
                    width: 36,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (!isActive) {
          // Normal idle state — invisible (no visual noise). Celah setelah
          // anak terakhir tidak memakan tempat (tanpa pita kosong di bawah).
          return SizedBox(height: index == group.length ? 0 : 8);
        }

        // Reorder di antara saudara — invisible until hover, smooth transition
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: isHovered ? 14 : 8,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: isHovered ? 1.0 : 0.0,
            child: Center(
              child: Container(
                height: 3,
                margin: EdgeInsets.only(left: indent),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Accordion group: root card + animated children ───────────────────────
  Widget _buildAccordionGroup(
    SubTaskModel root,
    SubTaskTree tree,
    List<SubTaskModel> all,
    MyTaskProvider provider,
    bool isDark,
    Color cardColor,
    Color borderColor,
    Color divColor,
    AppLocalizations l10n, {
    required bool draggable,
    required bool reserveHandle,
  }) {
    final hasChildren = tree.hasChildren(root.id);
    final isExpanded = _expandedSubTaskIds.contains(root.id);

    // Tinted bg makes children visually distinct from root level
    final childrenBg = AppGlass.of(context).inset;
    final accentColor = AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.25);

    final addChildFooter = GestureDetector(
      onTap: () => _showCreateSheet(context, provider, reffId: root.id),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Icons.add_rounded,
                  size: 14, color: AppGlass.of(context).accentInk(AppColors.primary)),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.subTaskAddChild,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppGlass.of(context).accentInk(AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );

    final canAddChild = !provider.isTaskLocked(widget.taskId) &&
        AccessRules.of(context).canAddSubTask(provider.taskFor(widget.taskId));

    if (!hasChildren) {
      return _buildDraggableItem(root, tree, all, provider,
          depth: 0,
          draggable: draggable,
          reserveHandle: reserveHandle,
          footer: canAddChild ? addChildFooter : null);
    }

    // Has children: single outer card with root + accordion children
    return GlassSurface(
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDraggableItem(root, tree, all, provider,
              depth: 0,
              draggable: draggable,
              reserveHandle: reserveHandle,
              showBorder: false),
          // Animated children section
          ClipRect(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: isExpanded
                  ? ColoredBox(
                      color: childrenBg,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: accentColor, width: 3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Divider(height: 1, color: borderColor),
                            _buildChildrenSection(
                                root.id, tree, all, provider, isDark,
                                childrenBg, borderColor, divColor, 1,
                                reserveHandle: reserveHandle),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          // "Add sub-item" selalu tampil (collapsed maupun expanded)
          if (canAddChild) ...[
            Divider(height: 1, color: borderColor),
            addChildFooter,
          ],
        ],
      ),
    );
  }

  // ── Recursive children section inside accordion ──────────────────────────
  // Tiap level: celah drop untuk mengurutkan ulang saudara (induk sama) dan
  // handle drag; subtask tidak bisa dipindah ke induk lain.
  Widget _buildChildrenSection(
    int parentId,
    SubTaskTree tree,
    List<SubTaskModel> all,
    MyTaskProvider provider,
    bool isDark,
    Color cardColor,
    Color borderColor,
    Color divColor,
    int depth, {
    required bool reserveHandle,
  }) {
    if (depth > _maxDepth) return const SizedBox.shrink();
    final group = tree.childrenOf(parentId);
    var children = group;
    // Apply filter
    if (_filter == 1) children = children.where((c) => !c.isComplete).toList();
    if (_filter == 2) children = children.where((c) => c.isComplete).toList();
    if (children.isEmpty) return const SizedBox.shrink();

    final draggable = _canReorder(
      group,
      provider.taskFor(widget.taskId),
      AccessRules.of(context),
      provider.isTaskLocked(widget.taskId),
    );

    final items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      final child = children[i];
      final childHasChildren = tree.hasChildren(child.id);
      final childExpanded = _expandedSubTaskIds.contains(child.id);

      // Gap target — sibling reorder (hidden when filter active)
      if (_filter == 0) {
        items.add(KeyedSubtree(
          key: ValueKey('cgap_${parentId}_$i'),
          child: _buildGapTarget(
            parentId: parentId,
            index: i,
            group: group,
            depth: depth,
            provider: provider,
            divColor: divColor,
          ),
        ));
      }

      // Child tile — drag handle when its sibling group can be reordered
      items.add(KeyedSubtree(
        key: ValueKey('ctile_${child.id}'),
        child: _buildDraggableItem(child, tree, all, provider,
            depth: depth,
            draggable: draggable,
            reserveHandle: reserveHandle,
            showBorder: false,
            footer: null,
            overrideCardColor: cardColor),
      ));

      // Recursive grandchildren accordion
      if (childHasChildren) {
        items.add(ClipRect(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: childExpanded
                ? _buildChildrenSection(child.id, tree, all, provider, isDark,
                    cardColor, borderColor, divColor, depth + 1,
                    reserveHandle: reserveHandle)
                : const SizedBox.shrink(),
          ),
        ));
      }

      // Divider below each child (visual separation inside the accordion card);
      // yang terakhir memakai garis berikutnya (footer / induk), tidak dobel.
      if (i < children.length - 1) {
        items.add(Divider(height: 1, color: borderColor));
      }
    }

    // Final gap target — after last child (hidden when filter active)
    if (_filter == 0) {
      items.add(KeyedSubtree(
        key: ValueKey('cgap_${parentId}_${children.length}'),
        child: _buildGapTarget(
          parentId: parentId,
          index: children.length,
          group: group,
          depth: depth,
          provider: provider,
          divColor: divColor,
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: items,
    );
  }

  Widget _buildFilterPill(String label, int value, bool isDark) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : (isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : AppColors.primary.withValues(alpha: 0.06)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: selected
                  ? Colors.white
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.55)
                      : AppGlass.of(context).ink2),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyTaskProvider>();
    final l10n = AppLocalizations.of(context);
    final all = provider.subTasksFor(widget.taskId);
    final isLoading = provider.isLoadingSubTasksFor(widget.taskId);
    final isDark = widget.isDark;
    final parentIds = _allParentIds(all);
    final allExpanded =
        parentIds.isNotEmpty && parentIds.every(_expandedSubTaskIds.contains);

    final cardColor = AppGlass.of(context).fill;
    final borderColor = AppGlass.of(context).sep;
    final divColor = AppGlass.of(context).sep;

    // Pre-fetch files for all subtasks so tiles can show attachment count
    if (all.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final p = context.read<MyTaskProvider>();
        for (final sub in all) {
          if (!_filesFetchTriggered.contains(sub.id) &&
              !p.isSubTaskFilesFetched(widget.taskId, sub.id)) {
            _filesFetchTriggered.add(sub.id);
            p.fetchSubTaskFiles(widget.taskId, sub.id);
          }
        }
      });
    }

    final doneCount = all.where((s) => s.isComplete).length;
    final totalCount = all.length;
    final progressValue = totalCount > 0 ? doneCount / totalCount : 0.0;

    final access = AccessRules.of(context);
    final canViewSubTasks = access.canViewSubTasks;
    final canAddSubTask = !provider.isTaskLocked(widget.taskId) &&
        access.canAddSubTask(provider.taskFor(widget.taskId));

    // Pohon seperti web: urutan position → dibuat, level dari rantai reff_id.
    final tree = SubTaskTree.of(all);
    final locked = provider.isTaskLocked(widget.taskId);
    final task = provider.taskFor(widget.taskId);
    final rootGroup = SubTaskOrder.siblings(all, null);
    final rootsDraggable = _canReorder(rootGroup, task, access, locked);
    // Begitu ada kelompok yang bisa diurutkan, setiap baris memakai ruang
    // handle supaya indentasi per level sama.
    final reserveHandle = rootsDraggable ||
        all.any((s) =>
            tree.hasChildren(s.id) &&
            _canReorder(tree.childrenOf(s.id), task, access, locked));

    final header = ColoredBox(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Title row ────────────────────────────────────────────────────
          Padding(
            padding: (canAddSubTask || parentIds.isNotEmpty)
                ? EdgeInsets.fromLTRB(16, 4, 16, all.isEmpty ? 4 : 0)
                : EdgeInsets.fromLTRB(16, 12, 16, all.isEmpty ? 12 : 6),
            child: Row(
              children: [
                Icon(Icons.checklist_rounded,
                    size: 15, color: AppGlass.of(context).ink2),
                const SizedBox(width: 6),
                Text(
                  l10n.subTasksTitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.7)
                        : AppGlass.of(context).ink2,
                    letterSpacing: 0.3,
                  ),
                ),
                if (all.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$doneCount/$totalCount',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppGlass.of(context).accentInk(AppColors.primary),
                      ),
                    ),
                  ),
                ],
                if (all.isNotEmpty && parentIds.isNotEmpty) ...[
                  // Area sentuh diperluas (dulu 31 x 23 dp); gambar tombolnya tetap.
                  GestureDetector(
                    onTap: allExpanded ? _collapseAll : () => _expandAll(all),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : AppColors.grey100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          allExpanded
                              ? Icons.unfold_less_rounded
                              : Icons.unfold_more_rounded,
                          size: 15,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.5)
                              : AppGlass.of(context).ink2,
                        ),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (canAddSubTask)
                  GestureDetector(
                    onTap: () => _showCreateSheet(context, provider),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded,
                                size: 14, color: AppGlass.of(context).accentInk(AppColors.primary)),
                            const SizedBox(width: 3),
                            Text(
                              l10n.subTaskAdd,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppGlass.of(context).accentInk(AppColors.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ── Progress bar ─────────────────────────────────────────────────
          if (all.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Stack(
                children: [
                  // Track
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Fill
                  FractionallySizedBox(
                    widthFactor: progressValue,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      height: 4,
                      decoration: BoxDecoration(
                        color: progressValue >= 1.0
                            ? AppColors.success
                            : AppColors.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // ── Filter pills ──────────────────────────────────────────────────
          if (all.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
              child: Row(
                children: [
                  _buildFilterPill(l10n.all, 0, isDark),
                  const SizedBox(width: 6),
                  _buildFilterPill(l10n.subTaskFilterActive, 1, isDark),
                  const SizedBox(width: 6),
                  _buildFilterPill(l10n.subTaskFilterCompleted, 2, isDark),
                ],
              ),
            ),
        ],
      ),
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (locked && canViewSubTasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LockedHint(label: l10n.taskLockedHint),
          ),
        if (isLoading)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primary),
              ),
            ),
          )
        else if (all.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Text(
                canViewSubTasks ? l10n.subTaskEmpty : l10n.accessDenied,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppGlass.of(context).ink2,
                ),
              ),
            ),
          )
        else ...[
            // Accordion groups: root gap targets + accordion cards
            ...() {
              final roots = tree.roots;
              // Filter display-only (roots used for D&D position stays unfiltered)
              final visibleRoots = _filter == 0
                  ? roots
                  : _filter == 1
                      ? roots.where((r) => !r.isComplete).toList()
                      : roots.where((r) => r.isComplete).toList();
              if (visibleRoots.isEmpty && _filter != 0) {
                return <Widget>[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Center(
                      child: Text(
                        _filter == 1
                            ? l10n.subTaskNoActive
                            : l10n.subTaskNoCompleted,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppGlass.of(context).ink2,
                        ),
                      ),
                    ),
                  ),
                ];
              }
              Widget rootGap(int index) => KeyedSubtree(
                    key: ValueKey('rgap_$index'),
                    child: _buildGapTarget(
                      parentId: null,
                      index: index,
                      group: rootGroup,
                      depth: 0,
                      provider: provider,
                      divColor: divColor,
                    ),
                  );
              final items = <Widget>[];
              for (int i = 0; i < visibleRoots.length; i++) {
                final root = visibleRoots[i];
                // Celah hanya di sekitar subtask level teratas yang asli;
                // yang diselamatkan (induknya hilang) tampil sesudahnya.
                if (_filter == 0 && i <= rootGroup.length) {
                  items.add(rootGap(i));
                }
                items.add(KeyedSubtree(
                  key: ValueKey('rgroup_${root.id}'),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildAccordionGroup(
                        root, tree, all, provider, isDark,
                        cardColor, borderColor, divColor, l10n,
                        draggable: rootsDraggable && !tree.isRescued(root.id),
                        reserveHandle: reserveHandle),
                  ),
                ));
              }
              if (_filter == 0 && visibleRoots.length <= rootGroup.length) {
                items.add(rootGap(rootGroup.length));
              }
              return items;
            }(),
          ],
        ],
    );

    if (widget.builder != null) {
      return widget.builder!(header, body);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [header, const SizedBox(height: 10), body],
    );
  }

}
