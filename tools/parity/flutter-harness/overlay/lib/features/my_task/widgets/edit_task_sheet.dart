import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/constants/app_permissions.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/my_task/models/label_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_member_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_model.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/my_task/widgets/priority_utils.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/shared/widgets/html_text.dart';

Future<bool> showEditTaskSheet(BuildContext context, TaskModel task) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (_) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: context.read<MyTaskProvider>()),
        ChangeNotifierProvider.value(value: context.read<PermissionProvider>()),
      ],
      child: _EditTaskSheet(task: task),
    ),
  );
  return result ?? false;
}

// ─────────────────────────────────────────────────────────────────────────────

class _EditTaskSheet extends StatefulWidget {
  final TaskModel task;
  const _EditTaskSheet({required this.task});

  @override
  State<_EditTaskSheet> createState() => _EditTaskSheetState();
}

class _EditTaskSheetState extends State<_EditTaskSheet> {
  final _headingCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _memberQueryCtrl = TextEditingController();

  late String _priority;
  DateTime? _startDate;
  DateTime? _dueDate;
  late TimeOfDay _startTime;
  late TimeOfDay _dueTime;
  int? _categoryId;
  int? _initialCategoryId;
  bool _categoryPreselected = false;
  late List<int> _labelIds;

  // Member tracking
  late List<TaskMemberModel> _displayMembers;
  final Set<int> _membersToRemove = {};
  final List<TaskMemberModel> _membersToAdd = [];
  bool _showMemberSearch = false;
  String _memberQuery = '';

  ScrollController? _listScrollCtrl;
  final _sheetCtrl = DraggableScrollableController();
  bool _prevSearchingUsers = false;
  late MyTaskProvider _provider;

  bool _isSaving = false;
  String? _errorMsg;

  static final _dateFmt = DateFormat('yyyy-MM-dd');
  static const _nullStartTime = TimeOfDay(hour: 0, minute: 0);
  static const _nullDueTime = TimeOfDay(hour: 23, minute: 59);

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _headingCtrl.text = t.heading;
    _descCtrl.text = htmlToPlainText(t.description);
    _priority = t.priority;
    _startDate = _dateOnly(t.startDateTime);
    _dueDate = _dateOnly(t.dueDateTime);
    _startTime = _origStartTime;
    _dueTime = _origDueTime;
    _labelIds = t.labels.map((l) => l.id).toList();
    _displayMembers = List.from(t.members);
    _categoryId = t.categoryId;
    _initialCategoryId = t.categoryId;
    if (aglDebugEnv['AGLIFT_EDIT_PICKER'] == '1' || aglDebugEnv['AGLIFT_EDIT_LABELS'] == '1') {
      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted) return;
        final dark = Theme.of(context).brightness == Brightness.dark;
        if (aglDebugEnv['AGLIFT_EDIT_LABELS'] == '1') {
          _showLabelPicker(context, _provider, dark);
        } else {
          _showCategoryPicker(context, _provider, dark);
        }
      });
      if (aglDebugEnv['AGLIFT_EDIT_HOLD'] != '1') {
        Future.delayed(const Duration(seconds: 6), () {
          if (mounted) Navigator.of(context).pop();
        });
      }
    }
    if (aglDebugEnv['AGLIFT_EDIT_MEMBERS'] == '1') {
      Future.delayed(const Duration(seconds: 3), () async {
        if (!mounted) return;
        setState(() => _showMemberSearch = true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (!mounted) return;
        if (_sheetCtrl.isAttached && _sheetCtrl.size < 0.94) {
          await _sheetCtrl.animateTo(0.95, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }
        _scrollToBottom();
      });
    }
    final pickerHook = aglDebugEnv['AGLIFT_EDIT_DATE'];
    if (pickerHook == 'date' || pickerHook == 'time') {
      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted) return;
        if (pickerHook == 'time') {
          _pickTime(true);
        } else {
          _pickDate(true);
        }
      });
    }

    // Simpan referensi provider sekarang (context valid di initState),
    // agar dispose() bisa removeListener tanpa akses context.
    _provider = context.read<MyTaskProvider>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _provider.fetchCategories().then((_) => _tryPreselectCategory());
      _provider.fetchLabels();
      _provider.fetchEditTaskUsers(widget.task.id, projectId: widget.task.projectId);
      _provider.addListener(_onProviderChanged);
    });
  }

  void _onProviderChanged() {
    if (!mounted) return;
    final p = context.read<MyTaskProvider>();
    // Scroll ke bawah saat loading user selesai dan panel search sedang terbuka
    if (_prevSearchingUsers && !p.isSearchingUsers && _showMemberSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
    _prevSearchingUsers = p.isSearchingUsers;
  }

  void _scrollToBottom() {
    final ctrl = _listScrollCtrl;
    if (ctrl != null && ctrl.hasClients) {
      ctrl.animateTo(
        ctrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _tryPreselectCategory() {
    if (_categoryPreselected || _categoryId != null || !mounted) return;
    final name = widget.task.categoryName;
    if (name == null) return;
    final match = context
        .read<MyTaskProvider>()
        .categories
        .where((c) => c.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (match != null) {
      setState(() {
        _categoryId = match.id;
        _initialCategoryId = match.id;
        _categoryPreselected = true;
      });
    }
  }

  bool get _isDirty {
    final t = widget.task;
    final origLabels = t.labels.map((l) => l.id).toSet();
    final labels = _labelIds.toSet();
    return _headingCtrl.text.trim() != t.heading.trim() ||
        _descCtrl.text.trim() != htmlToPlainText(t.description).trim() ||
        _priority != t.priority ||
        _isScheduleDirty ||
        _categoryId != _initialCategoryId ||
        origLabels.length != labels.length ||
        !origLabels.containsAll(labels) ||
        _membersToRemove.isNotEmpty ||
        _membersToAdd.isNotEmpty;
  }

  Future<void> _confirmDiscard() async {
    if (_isSaving) return;
    if (!_isDirty) {
      Navigator.pop(context, false);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.editTaskDiscardConfirm,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Text(l10n.editTaskDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.keepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).textInk(AppColors.error)),
            child: Text(l10n.discardChanges),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context, false);
  }

  static DateTime? _dateOnly(DateTime? dt) {
    if (dt == null) return null;
    return DateTime(dt.year, dt.month, dt.day);
  }

  static TimeOfDay? _parseTime(String? raw) {
    final parts = (raw ?? '').split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  static String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay get _origStartTime => _parseTime(widget.task.startTime) ?? _nullStartTime;
  TimeOfDay get _origDueTime => _parseTime(widget.task.dueTime) ?? _nullDueTime;

  bool get _isScheduleDirty {
    final t = widget.task;
    return _startDate != _dateOnly(t.startDateTime) ||
        _dueDate != _dateOnly(t.dueDateTime) ||
        _startTime != _origStartTime ||
        _dueTime != _origDueTime;
  }

  @override
  void dispose() {
    _headingCtrl.dispose();
    _descCtrl.dispose();
    _memberQueryCtrl.dispose();
    _sheetCtrl.dispose();
    _provider.removeListener(_onProviderChanged);
    super.dispose();
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    final heading = _headingCtrl.text.trim();
    if (heading.isEmpty) {
      setState(() => _errorMsg = AppLocalizations.of(context).editTaskTitleEmpty);
      return;
    }
    final scheduleDirty = _isScheduleDirty;
    final timesDirty = _startTime != _origStartTime || _dueTime != _origDueTime;
    if (timesDirty &&
        _startDate != null &&
        _dueDate != null &&
        DateUtils.isSameDay(_startDate, _dueDate) &&
        _dueTime.hour * 60 + _dueTime.minute <= _startTime.hour * 60 + _startTime.minute) {
      setState(() => _errorMsg = AppLocalizations.of(context).taskDueTimeAfterStart);
      return;
    }
    setState(() { _isSaving = true; _errorMsg = null; });

    final task = widget.task;
    final provider = context.read<MyTaskProvider>();

    final data = <String, dynamic>{
      'heading': heading,
      'description': editedHtml(task.description, _descCtrl.text.trim()),
      'priority': _priority,
      if (_startDate != null) 'start_date': _dateFmt.format(_startDate!),
      if (_startDate != null && scheduleDirty) 'start_time': _hhmm(_startTime),
      if (_dueDate != null) 'due_date': _dateFmt.format(_dueDate!),
      if (_dueDate != null && scheduleDirty) 'due_time': _hhmm(_dueTime),
      'task_category_id': _categoryId,
    };

    final (ok, err) = await provider.updateTask(task.id, data);
    if (!mounted) return;

    if (!ok) {
      setState(() { _isSaving = false; _errorMsg = err ?? AppLocalizations.of(context).editTaskSaveFailed; });
      return;
    }

    String? failure;

    // Sync labels if changed
    final origIds = task.labels.map((l) => l.id).toSet();
    if (origIds.difference(_labelIds.toSet()).isNotEmpty ||
        _labelIds.toSet().difference(origIds).isNotEmpty) {
      final ok = await provider.syncTaskLabels(task.id, _labelIds);
      if (!mounted) return;
      if (!ok) failure ??= provider.actionError ?? AppLocalizations.of(context).editTaskSaveFailed;
    }

    // Remove members
    for (final uid in _membersToRemove) {
      final ok = await provider.removeTaskMember(task.id, uid);
      if (!mounted) return;
      if (!ok) failure ??= provider.actionError ?? AppLocalizations.of(context).editTaskSaveFailed;
    }

    // Add new members
    if (_membersToAdd.isNotEmpty) {
      final ok = await provider.addTaskMembers(task.id, _membersToAdd.map((m) => m.id).toList());
      if (!mounted) return;
      if (!ok) failure ??= provider.actionError ?? AppLocalizations.of(context).editTaskSaveFailed;
    }

    await provider.fetchTaskDetail(task.id);
    if (!mounted) return;

    if (failure != null) {
      Fluttertoast.showToast(
        msg: failure,
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
    } else {
      Fluttertoast.showToast(msg: AppLocalizations.of(context).editTaskSaveSuccess);
    }
    Navigator.pop(context, true);
  }

  // ── Date picker ───────────────────────────────────────────────────────────

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final initial = isStart ? (_startDate ?? now) : (_dueDate ?? _startDate ?? now);
    final first = isStart
        ? now.subtract(const Duration(days: 365 * 2))
        : (_startDate ?? now.subtract(const Duration(days: 365 * 2)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: first,
      lastDate: DateTime(now.year + 5),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_dueDate != null && _dueDate!.isBefore(picked)) _dueDate = picked;
      } else {
        _dueDate = picked;
      }
    });
  }

  Future<void> _pickTime(bool isStart) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _dueTime,
      helpText: isStart ? l10n.taskStartTimeLabel : l10n.taskDueTimeLabel,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: Theme.of(ctx).brightness == Brightness.dark
                ? const ColorScheme.dark(primary: AppColors.primary, onPrimary: Colors.white)
                : const ColorScheme.light(primary: AppColors.primary, onPrimary: Colors.white),
          ),
          child: child!,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _dueTime = picked;
      }
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glass = AppGlass.of(context);
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmDiscard();
      },
      child: DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        shouldCloseOnMinExtent: false,
        controller: _sheetCtrl,
        builder: (_, scrollCtrl) {
        _listScrollCtrl = scrollCtrl;
        return GlassSurface(
        fill: glass.sheet,
        blur: 30,
        elevated: false,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Column(
          children: [
            _Handle(isDark: isDark),
            _SheetHeader(
              isSaving: _isSaving,
              onCancel: _isSaving ? null : _confirmDiscard,
              onSave: _isSaving ? null : _save,
              isDark: isDark,
            ),
            Divider(height: 1, color: glass.sep),
            if (_errorMsg != null)
              _ErrorBanner(message: _errorMsg!),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: EdgeInsets.fromLTRB(16, 20, 16, viewInsets + MediaQuery.of(context).padding.bottom + 32),
                children: [
                  _buildTitleSection(isDark),
                  const SizedBox(height: 18),
                  _buildPrioritySection(isDark),
                  const SizedBox(height: 18),
                  _buildDatesSection(isDark),
                  const SizedBox(height: 18),
                  _buildDescSection(isDark),
                  const SizedBox(height: 18),
                  _buildCategorySection(context, isDark),
                  const SizedBox(height: 18),
                  Consumer<PermissionProvider>(
                    builder: (_, perm, _) {
                      if (!perm.can(AppPermissions.taskLabels)) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabelsSection(context, isDark),
                          const SizedBox(height: 18),
                        ],
                      );
                    },
                  ),
                  _buildMemberSection(context, isDark),
                ],
              ),
            ),
          ],
        ),
        );
        },
      ),
    );
  }

  // ── Sections ──────────────────────────────────────────────────────────────

  Widget _buildTitleSection(bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(l10n.editTaskTitleSection, isDark),
        const SizedBox(height: 6),
        _InputBox(
          isDark: isDark,
          child: TextField(
            controller: _headingCtrl,
            autofocus: aglDebugEnv['AGLIFT_EDIT_FOCUS'] == '1',
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: 14, color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.editTaskTitleHint,
              hintStyle: TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
              fillColor: Colors.transparent,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrioritySection(bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(l10n.editTaskPriority, isDark),
        const SizedBox(height: 8),
        Row(
          children: ['low', 'medium', 'high'].map((p) {
            final isActive = _priority == p;
            final color = PriorityUtils.colorOf(p);
            final glass = AppGlass.of(context);
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _priority = p),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: EdgeInsets.only(right: p != 'high' ? 8 : 0),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isActive
                        ? color.withValues(alpha: isDark ? 0.22 : 0.12)
                        : glass.inset,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive ? color.withValues(alpha: 0.5) : glass.sep,
                      width: isActive ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(PriorityUtils.iconOf(p), size: 16,
                          color: isActive ? glass.chipInk(color) : AppGlass.of(context).ink2),
                      const SizedBox(height: 4),
                      Text(PriorityUtils.labelOf(p),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive ? glass.chipInk(color) : glass.ink2,
                          )),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }


  Widget _buildDatesSection(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final df = DateFormat('d MMM yyyy', DateFormatter.localeTag);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(l10n.editTaskSchedule, isDark),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Column(
              children: [
                _DateCard(
                  label: l10n.taskStart,
                  value: _startDate,
                  isDark: isDark,
                  formatter: df,
                  onTap: () => _pickDate(true),
                ),
                const SizedBox(height: 8),
                _TimeCard(
                  label: l10n.taskStartTimeLabel,
                  text: _hhmm(_startTime),
                  isDark: isDark,
                  onTap: () => _pickTime(true),
                ),
              ],
            )),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Icon(Icons.arrow_forward_rounded, size: 16, color: AppGlass.of(context).ink2),
            ),
            Expanded(child: Column(
              children: [
                _DateCard(
                  label: l10n.subTaskDateDue,
                  value: _dueDate,
                  isDark: isDark,
                  formatter: df,
                  onTap: () => _pickDate(false),
                ),
                const SizedBox(height: 8),
                _TimeCard(
                  label: l10n.taskDueTimeLabel,
                  text: _hhmm(_dueTime),
                  isDark: isDark,
                  onTap: () => _pickTime(false),
                ),
              ],
            )),
          ],
        ),
      ],
    );
  }

  Widget _buildDescSection(bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(l10n.taskDescription, isDark),
        const SizedBox(height: 6),
        _InputBox(
          isDark: isDark,
          child: TextField(
            controller: _descCtrl,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 4,
            minLines: 2,
            style: TextStyle(fontSize: 14, color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.editTaskDescHint,
              hintStyle: TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
              fillColor: Colors.transparent,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySection(BuildContext context, bool isDark) {
    return Consumer<MyTaskProvider>(
      builder: (_, provider, _) {
        final cats = provider.categories;
        final selName = cats.where((c) => c.id == _categoryId).map((c) => c.name).firstOrNull;

        final l10n = AppLocalizations.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Label(l10n.editTaskCategory, isDark),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => _showCategoryPicker(context, provider, isDark),
              child: _InputBox(
                isDark: isDark,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  child: Row(
                    children: [
                      Icon(Icons.label_outline_rounded, size: 16,
                          color: selName != null
                              ? AppGlass.of(context).accentInk(AppColors.primary)
                              : AppGlass.of(context).ink2),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(selName ?? l10n.editTaskCategoryHint,
                            style: TextStyle(
                              fontSize: 13,
                              color: selName != null
                                  ? (isDark ? Colors.white : AppColors.textPrimary)
                                  : AppGlass.of(context).ink2,
                            )),
                      ),
                      if (selName != null)
                        GestureDetector(
                          onTap: () => setState(() => _categoryId = null),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Icon(Icons.close_rounded, size: 16, color: AppGlass.of(context).ink2),
                          ),
                        )
                      else
                        Icon(Icons.keyboard_arrow_down_rounded,
                            size: 18, color: AppGlass.of(context).ink2),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showCategoryPicker(
      BuildContext context, MyTaskProvider provider, bool isDark) async {
    final bg = AppGlass.of(context).sheet;
    final picked = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _CategoryPickerSheet(
        categories: provider.categories,
        selectedId: _categoryId,
        isDark: isDark,
        bg: bg,
      ),
    );
    if (!mounted) return;
    setState(() => _categoryId = picked == -1 ? null : (picked ?? _categoryId));
  }

  Widget _buildLabelsSection(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Consumer<MyTaskProvider>(
      builder: (_, provider, _) {
        final allLabels = provider.labels;
        final selectedLabels =
            allLabels.where((l) => _labelIds.contains(l.id)).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Label(l10n.taskLabel, isDark),
            const SizedBox(height: 8),

            // Selected label chips
            if (selectedLabels.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: selectedLabels.map((lbl) {
                  final color = _parseColor(lbl.color);
                  final ink = AppGlass.of(context).chipInk(color);
                  return Container(
                    padding: const EdgeInsets.fromLTRB(8, 5, 6, 5),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: color.withValues(alpha: 0.45), width: 1.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 8, height: 8,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text(lbl.labelName,
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => setState(() => _labelIds.remove(lbl.id)),
                          behavior: HitTestBehavior.opaque,
                          child: Icon(Icons.close_rounded, size: 13, color: ink.withValues(alpha: 0.7)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
            ],

            // Picker trigger
            if (provider.isLoadingLabels)
              const _LoadingRow()
            else if (allLabels.isEmpty)
              Text(l10n.editTaskNoLabel,
                  style: TextStyle(fontSize: 12,
                      color: AppGlass.of(context).ink2))
            else
              GestureDetector(
                onTap: () => _showLabelPicker(context, provider, isDark),
                child: _InputBox(
                  isDark: isDark,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    child: Row(
                      children: [
                        Icon(Icons.sell_outlined, size: 16,
                            color: selectedLabels.isNotEmpty
                                ? AppGlass.of(context).accentInk(AppColors.primary)
                                : AppGlass.of(context).ink2),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            selectedLabels.isEmpty
                                ? l10n.editTaskLabelHint
                                : l10n.editTaskLabelAddMore,
                            style: TextStyle(
                              fontSize: 13,
                              color: selectedLabels.isNotEmpty
                                  ? AppGlass.of(context).ink2
                                  : AppGlass.of(context).ink2,
                            ),
                          ),
                        ),
                        Icon(Icons.keyboard_arrow_down_rounded,
                            size: 18, color: AppGlass.of(context).ink2),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _showLabelPicker(
      BuildContext context, MyTaskProvider provider, bool isDark) async {
    final bg = AppGlass.of(context).sheet;
    final result = await showModalBottomSheet<List<int>>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _LabelPickerSheet(
        labels: provider.labels,
        selectedIds: List.from(_labelIds),
        isDark: isDark,
        bg: bg,
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _labelIds = result);
  }

  Widget _buildMemberSection(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final effectiveMembers = _displayMembers
        .where((m) => !_membersToRemove.contains(m.id))
        .toList()
      ..addAll(_membersToAdd);

    return Consumer<MyTaskProvider>(
      builder: (_, provider, _) {
        final available = provider.userSearchResults
            .where((u) => !effectiveMembers.any((m) => m.id == u.id))
            .where((u) => _memberQuery.isEmpty ||
                u.name.toLowerCase().contains(_memberQuery.toLowerCase()))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Label(l10n.editTaskMembers, isDark),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    final willShow = !_showMemberSearch;
                    setState(() {
                      _showMemberSearch = willShow;
                      if (!willShow) {
                        _memberQuery = '';
                        _memberQueryCtrl.clear();
                      }
                    });
                    WidgetsBinding.instance.addPostFrameCallback((_) async {
                      if (!mounted) return;
                      if (willShow) {
                        // Expand sheet ke max dulu, baru scroll ke bawah
                        if (_sheetCtrl.isAttached && _sheetCtrl.size < 0.94) {
                          await _sheetCtrl.animateTo(
                            0.95,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          );
                        }
                        final ctrl = _listScrollCtrl;
                        if (ctrl != null && ctrl.hasClients) {
                          ctrl.animateTo(
                            ctrl.position.maxScrollExtent,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          );
                        }
                      } else {
                        // Tutup: kembalikan sheet ke ukuran awal
                        if (_sheetCtrl.isAttached && _sheetCtrl.size > 0.91) {
                          _sheetCtrl.animateTo(
                            0.9,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          );
                        }
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _showMemberSearch
                          ? AppColors.primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _showMemberSearch ? AppColors.primary.withValues(alpha: 0.4)
                            : AppGlass.of(context).sep,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showMemberSearch ? Icons.close_rounded : Icons.person_add_outlined,
                          size: 13,
                          color: _showMemberSearch
                              ? AppGlass.of(context).sheetChipInk(AppColors.primary)
                              : AppGlass.of(context).ink2,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _showMemberSearch ? l10n.editTaskMembersClose : l10n.editTaskMembersAdd,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _showMemberSearch
                                ? AppGlass.of(context).sheetChipInk(AppColors.primary)
                                : AppGlass.of(context).ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Current members chips
            if (effectiveMembers.isEmpty && !_showMemberSearch)
              Text(l10n.editTaskNoMember,
                  style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: effectiveMembers.map((m) {
                  final isNew = _membersToAdd.any((a) => a.id == m.id);
                  return _MemberChip(
                    member: m,
                    isDark: isDark,
                    isNew: isNew,
                    onRemove: () => setState(() {
                      if (isNew) {
                        _membersToAdd.removeWhere((a) => a.id == m.id);
                      } else {
                        _membersToRemove.add(m.id);
                      }
                    }),
                  );
                }).toList(),
              ),

            // Member search
            if (_showMemberSearch) ...[
              const SizedBox(height: 12),
              _InputBox(
                isDark: isDark,
                child: TextField(
                  controller: _memberQueryCtrl,
                  autofocus: true,
                  onChanged: (v) {
                    setState(() => _memberQuery = v);
                    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                  },
                  style: TextStyle(fontSize: 13, color: isDark ? Colors.white : AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.editTaskMembersSearch,
                    hintStyle: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
                    prefixIcon: Icon(Icons.search_rounded, size: 16, color: AppGlass.of(context).ink2),
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (provider.isSearchingUsers)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: _LoadingRow(),
                )
              else if (available.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _memberQuery.isEmpty ? l10n.editTaskMembersAllAdded : l10n.editTaskMembersUserNotFound,
                    style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  decoration: AppGlass.of(context).insetDecoration(radius: 12),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: available.length,
                    separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: AppGlass.of(context).sep),
                    itemBuilder: (_, i) {
                      final u = available[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() {
                          _membersToAdd.add(u);
                          _memberQuery = '';
                          _memberQueryCtrl.clear();
                          _showMemberSearch = false;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            children: [
                              _InitialAvatar(name: u.name, size: 30),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(u.name,
                                        style: TextStyle(
                                          fontSize: 13, fontWeight: FontWeight.w500,
                                          color: isDark ? Colors.white : AppColors.textPrimary,
                                        )),
                                    if (u.email != null)
                                      Text(u.email!,
                                          style: TextStyle(
                                              fontSize: 11, color: AppGlass.of(context).ink2)),
                                  ],
                                ),
                              ),
                              Icon(Icons.add_rounded, size: 16,
                                  color: AppGlass.of(context).accentInk(AppColors.primary)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  static Color _parseColor(String hex) {
    try {
      final clean = hex.replaceFirst('#', '');
      return Color(int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Category picker sheet (secondary modal)
// ─────────────────────────────────────────────────────────────────────────────

class _CategoryPickerSheet extends StatefulWidget {
  final List<TaskCategoryModel> categories;
  final int? selectedId;
  final bool isDark;
  final Color bg;

  const _CategoryPickerSheet({
    required this.categories,
    required this.selectedId,
    required this.isDark,
    required this.bg,
  });

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  String _query = '';
  final _ctrl = TextEditingController();

  List<TaskCategoryModel> get _filtered => _query.isEmpty
      ? widget.categories
      : widget.categories
          .where((c) => c.name.toLowerCase().contains(_query.toLowerCase()))
          .toList();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glass = AppGlass.of(context);
    final border = glass.sep;

    return GlassSurface(
      fill: widget.bg,
      blur: 30,
      elevated: false,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 36, height: 4,
              decoration: BoxDecoration(
                color: widget.isDark ? Colors.white12 : AppColors.grey300,
                borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            style: TextStyle(fontSize: 13,
                color: widget.isDark ? Colors.white : AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.editTaskCategorySearch,
              hintStyle: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
              prefixIcon: Icon(Icons.search_rounded, size: 16, color: AppGlass.of(context).ink2),
              filled: true,
              fillColor: glass.inset,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border)),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView(
              shrinkWrap: true,
              children: [
                _catTile(null, l10n.editTaskCategoryNone, true, border),
                ..._filtered.map((c) => _catTile(c.id, c.name, false, border)),
                if (_filtered.isEmpty && _query.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.editTaskCategoryNotFound,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: glass.ink2)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _catTile(int? id, String label, bool isNone, Color border) {
    final isSelected = id == widget.selectedId;
    final accent = AppGlass.of(context).sheetAccentInk(AppColors.primary);
    return InkWell(
      onTap: () => Navigator.pop(context, id ?? -1),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        child: Row(
          children: [
            Icon(isNone ? Icons.remove_circle_outline_rounded : Icons.label_rounded,
                size: 15,
                color: isSelected ? accent : AppGlass.of(context).ink2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? accent
                        : widget.isDark ? Colors.white : AppColors.textPrimary,
                  )),
            ),
            if (isSelected)
              Icon(Icons.check_rounded, size: 16, color: accent),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Label picker sheet (secondary modal)
// ─────────────────────────────────────────────────────────────────────────────

class _LabelPickerSheet extends StatefulWidget {
  final List<LabelModel> labels;
  final List<int> selectedIds;
  final bool isDark;
  final Color bg;

  const _LabelPickerSheet({
    required this.labels,
    required this.selectedIds,
    required this.isDark,
    required this.bg,
  });

  @override
  State<_LabelPickerSheet> createState() => _LabelPickerSheetState();
}

class _LabelPickerSheetState extends State<_LabelPickerSheet> {
  late List<int> _selected;
  String _query = '';
  final _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selectedIds);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static Color _parseColor(String hex) {
    try {
      final clean = hex.replaceFirst('#', '');
      return Color(int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  List<LabelModel> get _filtered => _query.isEmpty
      ? widget.labels
      : widget.labels
          .where((l) => l.labelName.toLowerCase().contains(_query.toLowerCase()))
          .toList();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glass = AppGlass.of(context);
    return GlassSurface(
      fill: widget.bg,
      blur: 30,
      elevated: false,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: widget.isDark ? Colors.white12 : AppColors.grey300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Header row
          Row(
            children: [
              Text(l10n.editTaskLabelTitle,
                  style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700,
                    color: widget.isDark ? Colors.white : AppColors.textPrimary,
                  )),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.pop(context, _selected),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(AppLocalizations.of(context).done,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Search field
          TextField(
            controller: _ctrl,
            autofocus: false,
            onChanged: (v) => setState(() => _query = v),
            style: TextStyle(fontSize: 13,
                color: widget.isDark ? Colors.white : AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.editTaskLabelSearch,
              hintStyle: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
              prefixIcon: Icon(Icons.search_rounded, size: 16, color: AppGlass.of(context).ink2),
              filled: true,
              fillColor: glass.inset,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: glass.sep)),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
            ),
          ),
          const SizedBox(height: 8),
          // Label list
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: _filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(l10n.editTaskLabelNotFound,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: glass.ink2)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: _filtered.length,
                    separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: glass.sep),
                    itemBuilder: (_, i) {
                      final lbl = _filtered[i];
                      final color = _parseColor(lbl.color);
                      final isSelected = _selected.contains(lbl.id);
                      return InkWell(
                        onTap: () => setState(() {
                          isSelected ? _selected.remove(lbl.id) : _selected.add(lbl.id);
                        }),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                          child: Row(
                            children: [
                              // Color dot
                              Container(
                                width: 12, height: 12,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                        color: color.withValues(alpha: 0.4),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(lbl.labelName,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      color: isSelected
                                          ? glass.accentInk(color)
                                          : widget.isDark ? Colors.white : AppColors.textPrimary,
                                    )),
                              ),
                              // Checkbox-style indicator
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 20, height: 20,
                                decoration: BoxDecoration(
                                  color: isSelected ? color : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isSelected ? color : (widget.isDark
                                        ? Colors.white.withValues(alpha: 0.2)
                                        : AppColors.grey300),
                                    width: isSelected ? 0 : 1.5,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(Icons.check_rounded,
                                        size: 13, color: Colors.white)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Private reusable widgets
// ─────────────────────────────────────────────────────────────────────────────

class _Handle extends StatelessWidget {
  final bool isDark;
  const _Handle({required this.isDark});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.only(top: 12, bottom: 4),
          width: 40, height: 4,
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );
}

class _SheetHeader extends StatelessWidget {
  final bool isSaving;
  final VoidCallback? onCancel;
  final VoidCallback? onSave;
  final bool isDark;

  const _SheetHeader({
    required this.isSaving,
    required this.onCancel,
    required this.onSave,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 8),
      child: Row(
        children: [
          TextButton(
            onPressed: onCancel,
            child: Text(AppLocalizations.of(context).cancel,
                style: TextStyle(
                  fontSize: 14,
                  color: AppGlass.of(context).ink2,
                )),
          ),
          Expanded(
            child: Text(
              AppLocalizations.of(context).editTaskSheetTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
          FilledButton(
            onPressed: onSave,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: isSaving
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(AppLocalizations.of(context).save,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, size: 15,
                color: AppGlass.of(context).chipInk(AppColors.error)),
            const SizedBox(width: 8),
            Expanded(child: Text(message,
                style: TextStyle(fontSize: 12,
                    color: AppGlass.of(context).chipInk(AppColors.error)))),
          ],
        ),
      );
}

class _Label extends StatelessWidget {
  final String text;
  final bool isDark;
  const _Label(this.text, this.isDark);

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(
        fontSize: 13, fontWeight: FontWeight.w600,
        color: AppGlass.of(context).ink2,
      ));
}

class _InputBox extends StatelessWidget {
  final bool isDark;
  final Widget child;
  const _InputBox({required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        decoration: AppGlass.of(context).insetDecoration(radius: 12),
        child: child,
      );
}

class _DateCard extends StatelessWidget {
  final String label;
  final DateTime? value;
  final bool isDark;
  final DateFormat formatter;
  final VoidCallback onTap;

  const _DateCard({
    required this.label,
    required this.value,
    required this.isDark,
    required this.formatter,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    final glass = AppGlass.of(context);
    final ink = glass.sheetChipInk(AppColors.primary);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: hasValue
              ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06)
              : glass.inset,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasValue ? AppColors.primary.withValues(alpha: 0.4) : glass.sep,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(label,
                    style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w600,
                      color: hasValue ? ink : glass.ink2,
                    )),
                const Spacer(),
                const SizedBox(height: 13),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 12,
                    color: hasValue ? ink : AppGlass.of(context).ink2),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    hasValue ? formatter.format(value!) : AppLocalizations.of(context).projectPickDate,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                      color: hasValue
                          ? (isDark ? Colors.white : AppColors.textPrimary)
                          : AppGlass.of(context).ink2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeCard extends StatelessWidget {
  final String label;
  final String text;
  final bool isDark;
  final VoidCallback onTap;

  const _TimeCard({
    required this.label,
    required this.text,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label $text',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(Icons.access_time_rounded, size: 12,
                  color: AppGlass.of(context).sheetChipInk(AppColors.primary)),
              const SizedBox(width: 5),
              Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberChip extends StatelessWidget {
  final TaskMemberModel member;
  final bool isDark;
  final bool isNew;
  final VoidCallback onRemove;

  const _MemberChip({
    required this.member,
    required this.isDark,
    required this.isNew,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isNew
        ? AppColors.success.withValues(alpha: 0.12)
        : AppGlass.of(context).inset;
    final borderColor = isNew
        ? AppColors.success.withValues(alpha: 0.4)
        : AppGlass.of(context).sep;

    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _InitialAvatar(name: member.name, size: 22),
          const SizedBox(width: 6),
          Text(member.name.split(' ').first,
              style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : AppColors.textPrimary,
              )),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            behavior: HitTestBehavior.opaque,
            child: Icon(Icons.close_rounded, size: 13, color: AppGlass.of(context).ink2),
          ),
        ],
      ),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  final String name;
  final double size;
  const _InitialAvatar({required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      width: size, height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [AppColors.primaryLight, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(initial,
            style: TextStyle(
              fontSize: size * 0.4,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            )),
      ),
    );
  }
}

class _LoadingRow extends StatelessWidget {
  const _LoadingRow();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
        const SizedBox(width: 10),
        Text(l10n.loading, style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2)),
      ],
    );
  }
}

