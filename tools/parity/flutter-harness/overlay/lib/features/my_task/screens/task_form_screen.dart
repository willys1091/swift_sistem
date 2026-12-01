import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/constants/app_permissions.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/my_task/models/label_model.dart';
import 'package:sistem_aglift/features/my_task/models/task_member_model.dart';
import 'package:sistem_aglift/features/entity/providers/entity_provider.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/my_task/widgets/priority_utils.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/features/project/providers/project_provider.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Step metadata
// ─────────────────────────────────────────────────────────────────────────────
class _StepMeta {
  final IconData icon;
  final String label;
  final bool skippable;
  const _StepMeta({required this.icon, required this.label, this.skippable = false});
}

const _kSteps = [
  _StepMeta(icon: Icons.edit_note_rounded,  label: 'basicInfo'),
  _StepMeta(icon: Icons.folder_rounded,     label: 'project', skippable: true),
  _StepMeta(icon: Icons.people_alt_rounded, label: 'members', skippable: true),
];

String _resolveStepLabel(BuildContext context, String key) {
  final l10n = AppLocalizations.of(context);
  return switch (key) {
    'basicInfo' => l10n.taskBasicInfo,
    'project'   => l10n.taskProjectStepLabel,
    'members'   => l10n.taskMembers,
    _           => key,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// Main screen
// ─────────────────────────────────────────────────────────────────────────────
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _pageCtrl = PageController();
  int _step = 0;

  // ── Step 1 data ─────────────────────────────────────────────────────────────
  final _headingCtrl = TextEditingController();
  final _descCtrl    = TextEditingController();
  String _priority   = 'medium';
  int?   _categoryId;
  DateTime? _startDate;
  DateTime? _dueDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _dueTime   = const TimeOfDay(hour: 18, minute: 0);
  final List<int> _selectedLabelIds = [];

  // ── Step 2 data — Project & Milestone ───────────────────────────────────────
  int?      _projectId;
  String?   _projectName;
  int?      _milestoneId;
  DateTime? _milestoneStart;  // date range dari milestone terpilih
  DateTime? _milestoneEnd;

  // ── Step 3 data — Members ───────────────────────────────────────────────────
  final _memberFilterCtrl = TextEditingController();
  String _memberQuery = '';
  final List<TaskMemberModel> _selectedMembers = [];
  List<TaskMemberModel> _availableUsers = [];
  bool _isLoadingUsers = false;

  // ── State ───────────────────────────────────────────────────────────────────
  int?   _createdTaskId;
  final Set<int> _createdMemberIds = {};
  bool   _isBusy           = false;
  bool   _isFinishing      = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MyTaskProvider>().fetchCategories();
      context.read<MyTaskProvider>().fetchLabels();
      context.read<ProjectProvider>().fetchProjects();   // pre-load for step 2
    });
    final debugStep = int.tryParse(aglDebugEnv['AGLIFT_FORM_STEP'] ?? '');
    if (debugStep != null) {
      Future.delayed(const Duration(seconds: 3), () { if (mounted) _goToStep(debugStep); });
    }
    final debugFill = int.tryParse(aglDebugEnv['AGLIFT_FORM_FILL'] ?? '');
    if (debugFill != null) {
      Future.delayed(const Duration(milliseconds: 2500), () => _aglFill(debugFill));
    }
    final debugMembers = int.tryParse(aglDebugEnv['AGLIFT_FORM_MEMBERS'] ?? '');
    if (debugMembers != null) {
      Future.delayed(const Duration(milliseconds: 3500), () => _aglMembers(debugMembers));
    }
  }

  void _aglFill(int projectId) {
    if (!mounted) return;
    final tasks = context.read<MyTaskProvider>();
    final projects = context.read<ProjectProvider>();
    final now = DateTime.now();
    final project = projects.projects.where((p) => p.id == projectId).firstOrNull ?? projects.projects.firstOrNull;
    setState(() {
      _startDate = DateTime(now.year, now.month, now.day);
      _dueDate = DateTime(now.year, now.month, now.day + 7);
      _categoryId = tasks.categories.firstOrNull?.id;
      if (tasks.labels.isNotEmpty && _selectedLabelIds.isEmpty) _selectedLabelIds.add(tasks.labels.first.id);
      if (project != null) {
        _projectId = project.id;
        _projectName = project.projectName;
      }
    });
    if (project == null) return;
    projects.fetchMilestones(project.id).then((_) {
      if (!mounted) return;
      final m = projects.milestones.where((m) => m.id == 2).firstOrNull ?? projects.milestones.firstOrNull;
      if (m == null) return;
      setState(() {
        _milestoneId = m.id;
        _milestoneStart = m.startDate;
        _milestoneEnd = m.endDate;
      });
    });
  }

  Future<void> _aglMembers(int projectId) async {
    if (!mounted) return;
    await context.read<ProjectProvider>().fetchMembers(projectId);
    if (!mounted) return;
    final projMembers = context.read<ProjectProvider>().members;
    setState(() {
      _availableUsers = projMembers
          .map((m) => TaskMemberModel(id: m.userId ?? m.id, name: m.name, email: m.email, avatar: m.avatar))
          .toList();
    });
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _headingCtrl.dispose();
    _descCtrl.dispose();
    _memberFilterCtrl.dispose();
    super.dispose();
  }

  // ── Navigation helpers ───────────────────────────────────────────────────────

  void _goToStep(int step) {
    setState(() { _step = step; _errorMsg = null; });
    _pageCtrl.animateToPage(
      step,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
    );
  }

  void _goBack() {
    if (_step > 0) _goToStep(_step - 1);
  }

  // ── Per-step actions ─────────────────────────────────────────────────────────

  /// Step 1 → validate → create/update task → go to step 2 (project).
  Future<void> _nextFromHeader() async {
    setState(() => _errorMsg = null);
    final l10n = AppLocalizations.of(context);
    if (_headingCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = l10n.taskTitleRequired);
      return;
    }
    if (_startDate == null) {
      setState(() => _errorMsg = l10n.taskStartRequired);
      return;
    }
    if (_dueDate == null) {
      setState(() => _errorMsg = l10n.taskDeadlineRequired);
      return;
    }
    if (DateUtils.isSameDay(_startDate, _dueDate) &&
        _minutesOf(_dueTime) <= _minutesOf(_startTime)) {
      setState(() => _errorMsg = l10n.taskDueTimeAfterStart);
      return;
    }

    setState(() => _isBusy = true);
    final fmt  = DateFormat('yyyy-MM-dd');
    final desc = _descCtrl.text.trim();
    final data = <String, dynamic>{
      'heading'    : _headingCtrl.text.trim(),
      if (desc.isNotEmpty) 'description': desc,
      'priority'   : _priority,
      'start_date' : fmt.format(_startDate!),
      'start_time' : _hhmm(_startTime),
      'due_date'   : fmt.format(_dueDate!),
      'due_time'   : _hhmm(_dueTime),
      if (_categoryId != null) 'task_category_id': _categoryId,
    };

    final provider = context.read<MyTaskProvider>();

    if (_createdTaskId != null) {
      final (ok, errMsg) = await provider.updateTask(_createdTaskId!, {
        ...data,
        'description': desc,
        'task_category_id': _categoryId,
      });
      if (!mounted) return;
      if (!ok) {
        setState(() { _isBusy = false; _errorMsg = errMsg ?? AppLocalizations.of(context).taskUpdateFailed; });
        return;
      }
      final labelsOk = await provider.syncTaskLabels(_createdTaskId!, _selectedLabelIds);
      if (!mounted) return;
      if (!labelsOk) {
        setState(() {
          _isBusy = false;
          _errorMsg = provider.actionError ?? AppLocalizations.of(context).editTaskSaveFailed;
        });
        return;
      }
      setState(() => _isBusy = false);
      _goToStep(1);
      return;
    }

    final entity = context.read<EntityProvider>().selectedEntity;
    final (ok, created, errMsg) = await provider.createTask({
      ...data,
      if (entity != null) 'user_ids': [entity.id],
    });
    if (!mounted) return;
    if (!ok || created == null) {
      setState(() { _isBusy = false; _errorMsg = errMsg ?? AppLocalizations.of(context).taskCreateFailed; });
      return;
    }

    final taskId = created.id;
    _createdTaskId = taskId;
    _createdMemberIds
      ..clear()
      ..addAll(created.members.map((m) => m.id));
    if (_selectedLabelIds.isNotEmpty) {
      final labelsOk = await provider.syncTaskLabels(taskId, _selectedLabelIds);
      if (!mounted) return;
      if (!labelsOk) {
        setState(() {
          _isBusy = false;
          _errorMsg = provider.actionError ?? AppLocalizations.of(context).editTaskSaveFailed;
        });
        return;
      }
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    _goToStep(1);
  }

  /// Step 2 → if project selected: validate milestone required, update task + fetch project members.
  ///          if no project: fetch all available users.
  ///          → go to step 3.

  /// True jika tanggal task di luar range milestone terpilih.
  bool get _hasDateConflict {
    if (_milestoneStart == null && _milestoneEnd == null) return false;
    if (_milestoneStart != null && _startDate != null && _startDate!.isBefore(_milestoneStart!)) return true;
    if (_milestoneEnd != null && _dueDate != null && _dueDate!.isAfter(_milestoneEnd!)) return true;
    return false;
  }

Future<void> _nextFromProject() async {
    // Milestone required when project is selected
    if (_projectId != null && _milestoneId == null) {
      setState(() => _errorMsg = AppLocalizations.of(context).taskMilestoneRequired);
      return;
    }

    setState(() => _isBusy = true);

    if (_projectId != null) {
      // Load project members as available users for step 3.
      // Project is NOT saved to task here — deferred to _finish() so that
      // fetchAvailableUsers (step 3) is never filtered by team mid-wizard.
      await context.read<ProjectProvider>().fetchMembers(_projectId!);
      if (!mounted) return;
      final projMembers = context.read<ProjectProvider>().members;
      setState(() {
        _availableUsers = projMembers
            .map((m) => TaskMemberModel(
                  id    : m.userId ?? m.id,
                  name  : m.name,
                  email : m.email,
                  avatar: m.avatar,
                ))
            .toList();
      });
    } else {
      // No project — load all available users (no team filter).
      setState(() => _selectedMembers.clear());
      await _loadAllUsers();
      if (!mounted) return;
    }

    setState(() => _isBusy = false);
    _goToStep(2);
  }

  /// Step 2 "Lewati" → clear project/milestone selection → load all users → step 3.
  Future<void> _skipProject() async {
    setState(() {
      _projectId      = null;
      _projectName    = null;
      _milestoneId    = null;
      _milestoneStart = null;
      _milestoneEnd   = null;
      _selectedMembers.clear();
      _isBusy         = true;
    });
    // No need to detach project from task — project is only saved in _finish().
    await _loadAllUsers();
    if (!mounted) return;
    setState(() => _isBusy = false);
    _goToStep(2);
  }

  /// Fetch task-level available users and store in [_availableUsers].
  Future<void> _loadAllUsers() async {
    if (_createdTaskId == null) return;
    setState(() => _isLoadingUsers = true);
    await context.read<MyTaskProvider>().fetchAvailableUsers(_createdTaskId!);
    if (!mounted) return;
    final results = context.read<MyTaskProvider>().userSearchResults;
    setState(() {
      _availableUsers  = List.from(results);
      _isLoadingUsers  = false;
    });
  }

  /// Step 3 (last) → add current user + selected members → finish.
  Future<void> _nextFromMembers() async {
    setState(() { _isBusy = true; _errorMsg = null; });
    final entity = context.read<EntityProvider>().selectedEntity;
    final ids    = _selectedMembers.map((m) => m.id).toSet();
    if (entity != null) ids.add(entity.id);
    ids.removeAll(_createdMemberIds);

    if (ids.isNotEmpty) {
      final provider = context.read<MyTaskProvider>();
      final ok = await provider.addTaskMembers(_createdTaskId!, ids.toList());
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _isBusy = false;
          _errorMsg = provider.actionError ?? AppLocalizations.of(context).generalError;
        });
        return;
      }
      _createdMemberIds.addAll(ids);
    }
    await _finish();
  }

  /// Refresh task list → pop → snackbar.
  Future<void> _finish() async {
    setState(() => _isFinishing = true);
    // Save project + milestone to task (deferred from step 2 to avoid
    // fetchAvailableUsers being filtered by project team mid-wizard).
    if (_projectId != null && _createdTaskId != null) {
      final (ok, errMsg) = await context.read<MyTaskProvider>().updateTask(
        _createdTaskId!,
        <String, dynamic>{
          'project_id'  : _projectId,
          if (_milestoneId != null) 'milestone_id': _milestoneId,
        },
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _isFinishing = false;
          _isBusy = false;
          _errorMsg = errMsg ?? AppLocalizations.of(context).generalError;
        });
        return;
      }
    }
    await context.read<MyTaskProvider>().fetchTasks();
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Text(AppLocalizations.of(context).taskCreatedSuccess),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Tombol X — jika task sudah terbuat, konfirmasi delete sebelum keluar.
  Future<void> _onClose() async {
    if (_isBusy || _isFinishing) return;
    if (_createdTaskId != null) {
      final l10n = AppLocalizations.of(context);
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.taskCancelTitle),
          content: Text(l10n.taskFormDiscardConfirm),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.back)),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.taskDeleteConfirm, style: TextStyle(color: AppGlass.of(context).textInk(AppColors.error))),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      final provider = context.read<MyTaskProvider>();
      final ok = await provider.deleteTask(_createdTaskId!);
      if (!mounted) return;
      if (!ok) {
        final messenger = ScaffoldMessenger.of(context);
        final message = provider.actionError ?? l10n.taskDeleteFailed;
        Navigator.pop(context);
        messenger.showSnackBar(SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
        return;
      }
    }
    Navigator.pop(context);
  }

  Future<void> _pickDate(bool isStart) async {
    FocusScope.of(context).unfocus();
    final now   = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Batas dari milestone (jika ada), fallback ke bebas
    final rangeFirst = _milestoneStart ?? today.subtract(const Duration(days: 365));
    final rangeLast  = _milestoneEnd   ?? DateTime(today.year + 5);

    final DateTime first, last;
    if (isStart) {
      first = rangeFirst;
      last  = rangeLast;
    } else {
      first = _startDate ?? rangeFirst;
      last  = rangeLast;
    }

    // Pastikan initialDate tidak di luar [first, last]
    final raw     = (isStart ? _startDate : _dueDate) ?? (isStart ? today : (_startDate ?? today));
    final initial = raw.isBefore(first) ? first : (raw.isAfter(last) ? last : raw);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).brightness == Brightness.dark
              ? const ColorScheme.dark(primary: AppColors.primary, onPrimary: Colors.white)
              : const ColorScheme.light(primary: AppColors.primary, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_dueDate != null && _dueDate!.isBefore(picked)) _dueDate = null;
        } else {
          _dueDate = picked;
        }
      });
    }
  }

  Future<void> _pickTime(bool isStart) async {
    FocusScope.of(context).unfocus();
    final l10n   = AppLocalizations.of(context);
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

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_step > 0 && !_isBusy && !_isFinishing) {
          _goBack();
        } else {
          _onClose();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          flexibleSpace: const GlassBarBackground(),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, size: 22),
            color: isDark ? Colors.white : AppColors.textPrimary,
            onPressed: (_isBusy || _isFinishing) ? null : _onClose,
          ),
          title: Text(
            AppLocalizations.of(context).createTask,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary),
          ),
        ),
        body: Column(
          children: [
            // Thin progress bar
            SizedBox(
              height: 3,
              child: LinearProgressIndicator(
                value: (_step + 1) / _kSteps.length,
                backgroundColor: isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                borderRadius: BorderRadius.zero,
              ),
            ),

            _StepBar(
              currentStep: _step,
              isDark: isDark,
              // Step 0 menunjukkan error merah jika tanggal konflik dengan milestone
              errorSteps: (_step > 0 && _hasDateConflict) ? const {0} : const {},
            ),

            // Error banner
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: _errorMsg != null
                  ? _ErrorBanner(message: _errorMsg!)
                  : const SizedBox.shrink(),
            ),

            // Page content
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  // Step 1 — Basic Info
                  _StepHeader(
                    headingCtrl: _headingCtrl,
                    descCtrl: _descCtrl,
                    priority: _priority,
                    categoryId: _categoryId,
                    selectedLabelIds: _selectedLabelIds,
                    startDate: _startDate,
                    dueDate: _dueDate,
                    startTime: _startTime,
                    dueTime: _dueTime,
                    isDark: isDark,
                    onPriorityChange: (p) {
                      FocusScope.of(context).unfocus();
                      setState(() => _priority = p);
                    },
                    onCategoryChange: (id) {
                      FocusScope.of(context).unfocus();
                      setState(() => _categoryId = id);
                    },
                    onLabelToggle: (id) => setState(() {
                      _selectedLabelIds.contains(id)
                          ? _selectedLabelIds.remove(id)
                          : _selectedLabelIds.add(id);
                    }),
                    onPickDate: _pickDate,
                    onPickTime: _pickTime,
                  ),

                  // Step 2 — Project & Milestone
                  _StepProject(
                    isDark: isDark,
                    selectedProjectId: _projectId,
                    selectedProjectName: _projectName,
                    selectedMilestoneId: _milestoneId,
                    taskStartDate: _startDate,
                    taskDueDate: _dueDate,
                    onProjectChanged: (id, name) => setState(() {
                      _projectId      = id;
                      _projectName    = name;
                      _milestoneId    = null;
                      _milestoneStart = null;
                      _milestoneEnd   = null;
                      _selectedMembers.clear();
                    }),
                    onMilestoneChanged: (id, msStart, msEnd) => setState(() {
                      _milestoneId    = id;
                      _milestoneStart = msStart;
                      _milestoneEnd   = msEnd;
                    }),
                  ),

                  // Step 3 — Members
                  _StepMembers(
                    filterCtrl: _memberFilterCtrl,
                    memberQuery: _memberQuery,
                    selectedMembers: List.from(_selectedMembers),
                    availableUsers: _availableUsers,
                    isLoadingUsers: _isLoadingUsers,
                    projectName: _projectName,
                    isDark: isDark,
                    onQueryChanged: (q) => setState(() => _memberQuery = q),
                    onAddMember: (m) {
                      if (!_selectedMembers.any((s) => s.id == m.id)) {
                        setState(() => _selectedMembers.add(m));
                      }
                    },
                    onRemoveMember: (id) =>
                        setState(() => _selectedMembers.removeWhere((m) => m.id == id)),
                  ),
                ],
              ),
            ),

            // Bottom navigation
            _BottomNav(
              step: _step,
              isBusy: _isBusy || _isFinishing,
              isDark: isDark,
              isUpdate: _createdTaskId != null,
              onBack: _step > 0 && !_isBusy ? _goBack : null,
              onNext: _isBusy
                  ? null
                  : switch (_step) {
                      0 => _nextFromHeader,
                      1 => _hasDateConflict ? null : _nextFromProject,
                      _ => _nextFromMembers,
                    },
              // "Lewati" hanya di step project (bukan di step terakhir)
              onSkip: _step == 1 && !_isBusy ? _skipProject : null,
              isLast: _step == _kSteps.length - 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step Indicator Bar
// ─────────────────────────────────────────────────────────────────────────────
class _StepBar extends StatelessWidget {
  final int currentStep;
  final bool isDark;
  final Set<int> errorSteps;
  const _StepBar({
    required this.currentStep,
    required this.isDark,
    this.errorSteps = const {},
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Row(
        children: [
          for (int i = 0; i < _kSteps.length; i++) ...[
            _StepCircle(
              index: i,
              current: currentStep,
              meta: _kSteps[i],
              isDark: isDark,
              hasError: errorSteps.contains(i),
            ),
            if (i < _kSteps.length - 1)
              Expanded(child: _StepLine(filled: currentStep > i)),
          ],
        ],
      ),
    );
  }
}

class _StepCircle extends StatelessWidget {
  final int index;
  final int current;
  final _StepMeta meta;
  final bool isDark;
  final bool hasError;
  const _StepCircle({
    required this.index,
    required this.current,
    required this.meta,
    required this.isDark,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDone   = index < current;
    final isActive = index == current;
    final isFuture = index > current;
    // "Done with error" — step sudah dilewati tapi ada konflik yang perlu diperbaiki
    final isDoneError = isDone && hasError;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: isActive ? 50 : 34,
          height: isActive ? 50 : 34,
          decoration: isActive
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.25), width: 3),
                )
              : isDoneError
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3), width: 2),
                    )
                  : null,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              width: isActive ? 42 : 34,
              height: isActive ? 42 : 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isActive
                    ? const LinearGradient(
                        colors: [AppColors.primaryLight, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isDoneError
                    ? AppColors.error
                    : isDone
                        ? AppColors.success
                        : isFuture
                            ? (isDark ? const Color(0xFF2A2A44) : AppColors.grey100)
                            : null,
                border: isFuture
                    ? Border.all(
                        color: isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300,
                      )
                    : null,
                boxShadow: isActive
                    ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.45), blurRadius: 12, offset: const Offset(0, 4))]
                    : isDoneError
                        ? [BoxShadow(color: AppColors.error.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))]
                        : null,
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: isDoneError
                      ? const Icon(Icons.warning_rounded, color: Colors.white, size: 16, key: ValueKey('error'))
                      : isDone
                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 16, key: ValueKey('done'))
                          : Icon(
                              meta.icon,
                              size: isActive ? 20 : 16,
                              color: isActive ? Colors.white : isFuture ? AppGlass.of(context).ink2 : Colors.white,
                              key: ValueKey('icon$index'),
                            ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _resolveStepLabel(context, meta.label),
          style: TextStyle(
            fontSize: 10,
            fontWeight: index == current ? FontWeight.w700 : FontWeight.w400,
            color: isDoneError
                ? AppColors.error
                : index == current
                    ? AppGlass.of(context).accentInk(AppColors.primary)
                    : index < current
                        ? AppGlass.of(context).textInk(AppColors.success)
                        : AppGlass.of(context).ink2,
          ),
        ),
        if (meta.skippable)
          Text('(${AppLocalizations.of(context).optional.toLowerCase()})',
              style: TextStyle(fontSize: 9, color: AppGlass.of(context).ink2)),
      ],
    );
  }
}

class _StepLine extends StatelessWidget {
  final bool filled;
  const _StepLine({required this.filled});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        height: 2,
        decoration: BoxDecoration(
          gradient: filled ? const LinearGradient(colors: [AppColors.success, AppColors.primary]) : null,
          // Tema gelap: garis redup (grey300 di gelap justru paling terang).
          color: filled
              ? null
              : (Theme.of(context).brightness == Brightness.dark
                  ? Colors.white.withValues(alpha: 0.15)
                  : AppColors.grey300),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bottom Navigation
// ─────────────────────────────────────────────────────────────────────────────
class _BottomNav extends StatelessWidget {
  final int step;
  final bool isBusy;
  final bool isLast;
  final bool isDark;
  final bool isUpdate;
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final VoidCallback? onSkip;

  const _BottomNav({
    required this.step,
    required this.isBusy,
    required this.isLast,
    required this.isDark,
    required this.isUpdate,
    required this.onBack,
    required this.onNext,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return GlassSurface(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding + 12),
      fill: AppGlass.of(context).sheet,
      blur: 24,
      elevated: false,
      borderRadius: BorderRadius.zero,
      child: Row(
        children: [
          // Back
          if (onBack != null)
            OutlinedButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 13),
              label: Text(AppLocalizations.of(context).back, style: const TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppGlass.of(context).ink2,
                side: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.15) : AppColors.grey300),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            )
          else
            const SizedBox(width: 4),

          const Spacer(),

          // Skip (project step only)
          if (onSkip != null) ...[
            TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                foregroundColor: AppGlass.of(context).ink2,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              child: Text(AppLocalizations.of(context).skip, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ),
            const SizedBox(width: 8),
          ],

          // Primary action
          FilledButton.icon(
            onPressed: onNext,
            icon: isBusy
                ? const SizedBox(width: 14, height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 16),
            label: Builder(builder: (ctx) {
              final l10n = AppLocalizations.of(ctx);
              return Text(
                isBusy
                    ? l10n.processing
                    : isLast
                        ? l10n.done
                        : step == 0
                            ? (isUpdate ? l10n.updateAndContinue : l10n.createAndContinue)
                            : l10n.next,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              );
            }),
            style: FilledButton.styleFrom(
              backgroundColor: isLast ? AppColors.success : AppColors.primary,
              foregroundColor: AppGlass.labelOn(context, isLast ? AppColors.success : AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step 1 — Basic Info
// ─────────────────────────────────────────────────────────────────────────────
class _StepHeader extends StatelessWidget {
  final TextEditingController headingCtrl;
  final TextEditingController descCtrl;
  final String priority;
  final int? categoryId;
  final List<int> selectedLabelIds;
  final DateTime? startDate;
  final DateTime? dueDate;
  final TimeOfDay startTime;
  final TimeOfDay dueTime;
  final bool isDark;
  final ValueChanged<String> onPriorityChange;
  final ValueChanged<int?> onCategoryChange;
  final ValueChanged<int> onLabelToggle;
  final void Function(bool) onPickDate;
  final void Function(bool) onPickTime;

  const _StepHeader({
    required this.headingCtrl,
    required this.descCtrl,
    required this.priority,
    required this.categoryId,
    required this.selectedLabelIds,
    required this.startDate,
    required this.dueDate,
    required this.startTime,
    required this.dueTime,
    required this.isDark,
    required this.onPriorityChange,
    required this.onCategoryChange,
    required this.onLabelToggle,
    required this.onPickDate,
    required this.onPickTime,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = AppGlass.of(context).fill;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepTitle(
            title: AppLocalizations.of(context).taskBasicInfo,
            subtitle: AppLocalizations.of(context).taskCreatedNote,
            isDark: isDark,
          ),
          const SizedBox(height: 20),

          _FieldLabel(label: AppLocalizations.of(context).taskTitleLabel, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark, cardColor: cardColor,
            child: TextFormField(
              controller: headingCtrl,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(fontSize: 14, color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).taskTitleHint,
                hintStyle: TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),

          const SizedBox(height: 14),
          _FieldLabel(label: AppLocalizations.of(context).taskDescription, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark, cardColor: cardColor,
            child: TextFormField(
              controller: descCtrl,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 4, minLines: 3,
              style: TextStyle(fontSize: 14, color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).taskDescriptionHint,
                hintStyle: TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),

          const SizedBox(height: 18),
          _FieldLabel(label: AppLocalizations.of(context).taskPriorityLabel, isDark: isDark),
          const SizedBox(height: 8),
          _PrioritySelector(selected: priority, isDark: isDark, onSelect: onPriorityChange),

          const SizedBox(height: 18),
          _FieldLabel(label: AppLocalizations.of(context).taskCategoryLabel, isDark: isDark),
          const SizedBox(height: 6),
          Consumer<MyTaskProvider>(
            builder: (context, provider, _) {
              if (provider.categoriesError != null &&
                  provider.categories.isEmpty &&
                  !provider.isLoadingCategories) {
                return Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(provider.categoriesError!,
                          style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2)),
                    ),
                    TextButton(
                      onPressed: () => provider.fetchCategories(force: true),
                      child: Text(AppLocalizations.of(context).retry,
                          style: TextStyle(fontSize: 12, color: AppGlass.of(context).accentInk(AppColors.primary))),
                    ),
                  ],
                );
              }
              return _CategorySearch(
                categories: provider.categories,
                selectedId: categoryId,
                isDark: isDark,
                cardColor: cardColor,
                isLoading: provider.isLoadingCategories,
                onChanged: onCategoryChange,
              );
            },
          ),

          // Label picker (hanya tampil jika punya task_labels permission)
          Consumer2<MyTaskProvider, PermissionProvider>(
            builder: (context, provider, perm, _) {
              if (!perm.can(AppPermissions.taskLabels)) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 18),
                  _FieldLabel(label: AppLocalizations.of(context).taskLabel, isDark: isDark),
                  const SizedBox(height: 8),
                  _LabelSearch(
                    labels: provider.labels,
                    selectedIds: selectedLabelIds,
                    isDark: isDark,
                    cardColor: cardColor,
                    isLoading: provider.isLoadingLabels,
                    error: provider.labelsError,
                    onRetry: () => provider.fetchLabels(force: true),
                    onToggle: onLabelToggle,
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 18),
          _FieldLabel(label: AppLocalizations.of(context).taskScheduleLabel, isDark: isDark),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    _DatePickerBtn(
                      label: AppLocalizations.of(context).taskStart,
                      value: startDate, isDark: isDark, cardColor: cardColor,
                      onTap: () => onPickDate(true),
                    ),
                    const SizedBox(height: 8),
                    _TimePickerBtn(
                      label: AppLocalizations.of(context).taskStartTimeLabel,
                      time: startTime, isDark: isDark,
                      onTap: () => onPickTime(true),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.arrow_forward_rounded, size: 16, color: AppGlass.of(context).ink2),
              ),
              Expanded(
                child: Column(
                  children: [
                    _DatePickerBtn(
                      label: AppLocalizations.of(context).taskDeadline,
                      value: dueDate, isDark: isDark, cardColor: cardColor,
                      onTap: () => onPickDate(false),
                    ),
                    const SizedBox(height: 8),
                    _TimePickerBtn(
                      label: AppLocalizations.of(context).taskDueTimeLabel,
                      time: dueTime, isDark: isDark,
                      onTap: () => onPickTime(false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step 2 — Project & Milestone
// ─────────────────────────────────────────────────────────────────────────────
class _StepProject extends StatefulWidget {
  final bool isDark;
  final int?      selectedProjectId;
  final String?   selectedProjectName;
  final int?      selectedMilestoneId;
  final DateTime? taskStartDate;
  final DateTime? taskDueDate;
  final void Function(int? id, String? name) onProjectChanged;
  final void Function(int? id, DateTime? start, DateTime? end) onMilestoneChanged;

  const _StepProject({
    required this.isDark,
    required this.selectedProjectId,
    required this.selectedProjectName,
    required this.selectedMilestoneId,
    required this.taskStartDate,
    required this.taskDueDate,
    required this.onProjectChanged,
    required this.onMilestoneChanged,
  });

  @override
  State<_StepProject> createState() => _StepProjectState();
}

class _StepProjectState extends State<_StepProject> {
  /// Check if task dates are outside the selected milestone range.
  bool _isDateOutsideRange(DateTime? milestoneStart, DateTime? milestoneEnd) {
    if (milestoneStart == null && milestoneEnd == null) return false;
    final start = widget.taskStartDate;
    final due   = widget.taskDueDate;
    if (start == null && due == null) return false;
    if (milestoneStart != null && start != null && start.isBefore(milestoneStart)) return true;
    if (milestoneEnd   != null && due   != null && due.isAfter(milestoneEnd))       return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n      = AppLocalizations.of(context);
    final cardColor = AppGlass.of(context).fill;
    final dateFmt   = DateFormat('d MMM yyyy', DateFormatter.localeTag);

    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        // Find selected milestone to check date range
        final selectedMilestone = widget.selectedMilestoneId == null
            ? null
            : provider.milestones.where((m) => m.id == widget.selectedMilestoneId).firstOrNull;
        final msStart = selectedMilestone?.startDate;
        final msEnd   = selectedMilestone?.endDate;
        final dateWarn = _isDateOutsideRange(msStart, msEnd);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StepTitle(
                title: l10n.taskProjectStep,
                subtitle: l10n.taskProjectStepSubtitle,
                isDark: widget.isDark,
              ),
              const SizedBox(height: 20),

              // ── Project selector ───────────────────────────────────────────
              _FieldLabel(label: l10n.taskProjectLabel, isDark: widget.isDark),
              const SizedBox(height: 6),
              _ProjectSearch(
                projects: provider.projects,
                selectedId: widget.selectedProjectId,
                selectedName: widget.selectedProjectName,
                isDark: widget.isDark,
                cardColor: cardColor,
                isLoading: provider.isLoading,
                onChanged: (id, name) {
                  widget.onProjectChanged(id, name);
                  if (id != null) provider.fetchMilestones(id);
                },
              ),

              // ── Milestone selector (only when project is selected) ─────────
              if (widget.selectedProjectId != null) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    _FieldLabel(label: l10n.taskMilestoneLabel, isDark: widget.isDark),
                    const SizedBox(width: 4),
                    // Required asterisk
                    const Text('*', style: TextStyle(fontSize: 13, color: AppColors.error,
                        fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 6),
                if (provider.isLoadingMilestones)
                  _InputBox(
                    isDark: widget.isDark, cardColor: cardColor,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      child: Row(children: [
                        const SizedBox(width: 14, height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                        const SizedBox(width: 10),
                        Text(l10n.taskMilestoneLoading,
                            style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
                      ]),
                    ),
                  )
                else
                  _MilestoneSelector(
                    milestones: provider.milestones,
                    selectedId: widget.selectedMilestoneId,
                    isDark: widget.isDark,
                    cardColor: cardColor,
                    onChanged: widget.onMilestoneChanged,
                  ),
              ],

              // ── Date range error (hard constraint) ────────────────────────
              if (dateWarn) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: widget.isDark ? 0.12 : 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_rounded, size: 14, color: AppColors.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.taskDateOutsideMilestone(
                            '${msStart != null ? dateFmt.format(msStart) : '?'}'
                            ' – '
                            '${msEnd != null ? dateFmt.format(msEnd) : '?'}',
                          ),
                          style: TextStyle(fontSize: 11, color: AppGlass.of(context).chipInk(AppColors.error), height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // ── Info hint ──────────────────────────────────────────────────
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: widget.isDark ? 0.1 : 0.06),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.info.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.taskProjectSkipHint,
                        style: TextStyle(fontSize: 11, color: AppGlass.of(context).chipInk(AppColors.info), height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Project searchable dropdown
// ─────────────────────────────────────────────────────────────────────────────
class _ProjectSearch extends StatefulWidget {
  final List projects;   // List<ProjectModel>
  final int?    selectedId;
  final String? selectedName;
  final bool    isDark;
  final Color   cardColor;
  final bool    isLoading;
  final void Function(int? id, String? name) onChanged;

  const _ProjectSearch({
    required this.projects,
    required this.selectedId,
    required this.selectedName,
    required this.isDark,
    required this.cardColor,
    required this.isLoading,
    required this.onChanged,
  });

  @override
  State<_ProjectSearch> createState() => _ProjectSearchState();
}

class _ProjectSearchState extends State<_ProjectSearch> {
  final _ctrl = TextEditingController();
  final _dropdownKey = GlobalKey();
  bool   _isOpen = false;
  String _query  = '';

  @override
  void initState() {
    super.initState();
    if (aglDebugEnv['AGLIFT_FORM_OPEN'] == 'project') {
      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted || _isOpen) return;
        _open();
        for (final ms in [1200, 2600, 4200, 6000, 8000]) {
          Future.delayed(Duration(milliseconds: ms), () {
            if (!mounted) return;
            FocusManager.instance.primaryFocus?.unfocus();
            Future.delayed(const Duration(milliseconds: 500), () {
              final ctx = _dropdownKey.currentContext;
              if (mounted && ctx != null) {
                Scrollable.ensureVisible(ctx, alignment: 1.0, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
              }
            });
          });
        }
      });
    }
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  List get _filtered {
    if (_query.isEmpty) return widget.projects;
    final q = _query.toLowerCase();
    return widget.projects
        .where((p) => (p.projectName as String).toLowerCase().contains(q))
        .toList();
  }

  void _open() {
    setState(() => _isOpen = true);
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted && _dropdownKey.currentContext != null) {
        Scrollable.ensureVisible(
          _dropdownKey.currentContext!,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: 1.0,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  void _select(int? id, String? name) {
    setState(() { _isOpen = false; _query = ''; });
    _ctrl.clear();
    widget.onChanged(id, name);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading && widget.projects.isEmpty) {
      return _InputBox(
        isDark: widget.isDark, cardColor: widget.cardColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            const SizedBox(width: 14, height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
            const SizedBox(width: 10),
            Text(AppLocalizations.of(context).taskProjectLoading,
                style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
          ]),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            if (_isOpen) {
              setState(() { _isOpen = false; _ctrl.clear(); _query = ''; });
            } else {
              _open();
            }
          },
          child: _InputBox(
            isDark: widget.isDark, cardColor: widget.cardColor,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.folder_outlined, size: 16,
                      color: widget.selectedId != null ? AppGlass.of(context).accentInk(AppColors.primary) : AppGlass.of(context).ink2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.selectedName ?? AppLocalizations.of(context).taskProjectPlaceholder,
                      style: TextStyle(
                        fontSize: 13,
                        color: widget.selectedId != null
                            ? (widget.isDark ? Colors.white : AppColors.textPrimary)
                            : AppGlass.of(context).ink2,
                      ),
                    ),
                  ),
                  if (widget.selectedId != null)
                    GestureDetector(
                      onTap: () => _select(null, null),
                      child: Icon(Icons.close_rounded, size: 16, color: AppGlass.of(context).ink2),
                    )
                  else
                    Icon(
                      _isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      size: 18, color: AppGlass.of(context).ink2,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_isOpen) ...[
          const SizedBox(height: 6),
          Container(
            key: _dropdownKey,
            constraints: const BoxConstraints(maxHeight: 260),
            decoration: BoxDecoration(
              color: widget.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: widget.isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: widget.isDark ? 0.3 : 0.08),
                  blurRadius: 12, offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: (v) => setState(() => _query = v),
                    style: TextStyle(fontSize: 13,
                        color: widget.isDark ? Colors.white : AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).taskProjectSearch,
                      hintStyle: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
                      prefixIcon: Icon(Icons.search_rounded, size: 16, color: AppGlass.of(context).ink2),
                      filled: true,
                      fillColor: widget.isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : AppColors.grey100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    shrinkWrap: true,
                    children: [
                      ..._filtered.map((p) => _ProjectTile(
                            name: p.projectName as String,
                            isSelected: widget.selectedId == (p.id as int),
                            isDark: widget.isDark,
                            onTap: () => _select(p.id as int, p.projectName as String),
                          )),
                      if (_filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(AppLocalizations.of(context).taskProjectNotFound,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ProjectTile extends StatelessWidget {
  final String name;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;
  const _ProjectTile({required this.name, required this.isSelected, required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.folder_rounded, size: 14,
                color: isSelected ? AppGlass.of(context).accentInk(AppColors.primary) : AppGlass.of(context).ink2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(name, style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? AppGlass.of(context).accentInk(AppColors.primary)
                    : (isDark ? Colors.white : AppColors.textPrimary),
              )),
            ),
            if (isSelected) Icon(Icons.check_rounded, size: 16, color: AppGlass.of(context).accentInk(AppColors.primary)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Milestone selector — pill style (single select)
// ─────────────────────────────────────────────────────────────────────────────
class _MilestoneSelector extends StatelessWidget {
  final List milestones;   // List<MilestoneModel>
  final int?  selectedId;
  final bool  isDark;
  final Color cardColor;
  final void Function(int? id, DateTime? start, DateTime? end) onChanged;

  const _MilestoneSelector({
    required this.milestones,
    required this.selectedId,
    required this.isDark,
    required this.cardColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (milestones.isEmpty) {
      return Text(
        AppLocalizations.of(context).taskMilestoneNone,
        style: TextStyle(fontSize: 12,
            color: isDark ? Colors.white.withValues(alpha: 0.4) : AppColors.textSecondary),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: milestones.map((m) {
        final isSelected = selectedId == (m.id as int);
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: GestureDetector(
            onTap: () => isSelected
                ? onChanged(null, null, null)
                : onChanged(m.id as int, m.startDate as DateTime?, m.endDate as DateTime?),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
                    : cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.5)
                      : isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.flag_rounded,
                    size: 13,
                    color: isSelected ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      m.milestoneTitle as String,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? AppGlass.of(context).chipInk(AppColors.primary)
                            : (isDark ? Colors.white.withValues(alpha: 0.8) : AppColors.textPrimary),
                      ),
                    ),
                  ),
                  if (isSelected) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_rounded, size: 13, color: AppGlass.of(context).chipInk(AppColors.primary)),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step 3 — Members
// ─────────────────────────────────────────────────────────────────────────────
class _StepMembers extends StatelessWidget {
  final TextEditingController filterCtrl;
  final String memberQuery;
  final List<TaskMemberModel> selectedMembers;
  final List<TaskMemberModel> availableUsers;
  final bool isLoadingUsers;
  final String? projectName;
  final bool isDark;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<TaskMemberModel> onAddMember;
  final ValueChanged<int> onRemoveMember;

  const _StepMembers({
    required this.filterCtrl,
    required this.memberQuery,
    required this.selectedMembers,
    required this.availableUsers,
    required this.isLoadingUsers,
    required this.projectName,
    required this.isDark,
    required this.onQueryChanged,
    required this.onAddMember,
    required this.onRemoveMember,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = AppGlass.of(context).fill;

    final filtered = memberQuery.isEmpty
        ? availableUsers
        : availableUsers.where((u) =>
            u.name.toLowerCase().contains(memberQuery.toLowerCase()) ||
            (u.email?.toLowerCase().contains(memberQuery.toLowerCase()) ?? false))
            .toList();

    final available = filtered
        .where((u) => !selectedMembers.any((s) => s.id == u.id))
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepTitle(
            title: AppLocalizations.of(context).taskAddMember,
            subtitle: projectName != null
                ? AppLocalizations.of(context).taskMemberFromProject(projectName!)
                : AppLocalizations.of(context).taskMemberRequired,
            isDark: isDark,
          ),
          const SizedBox(height: 20),

          // Selected chips
          if (selectedMembers.isNotEmpty) ...[
            _FieldLabel(
                label: AppLocalizations.of(context).taskSelectedMembers(selectedMembers.length),
                isDark: isDark),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: selectedMembers
                  .map((m) => _MemberChip(member: m, isDark: isDark,
                        onRemove: () => onRemoveMember(m.id)))
                  .toList(),
            ),
            const SizedBox(height: 16),
          ],

          // Search / filter field
          _FieldLabel(label: AppLocalizations.of(context).taskSearchMember, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark, cardColor: cardColor,
            child: TextField(
              controller: filterCtrl,
              onChanged: onQueryChanged,
              style: TextStyle(fontSize: 14, color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).taskSearchMemberHint,
                hintStyle: TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 13),
                suffixIcon: memberQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close_rounded, size: 16, color: AppGlass.of(context).ink2),
                        onPressed: () { filterCtrl.clear(); onQueryChanged(''); },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Loading
          if (isLoadingUsers)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5)),
            )
          // Available user tiles
          else if (available.isNotEmpty)
            ...available.map((u) => _UserResultTile(
                  member: u, isDark: isDark, cardColor: cardColor,
                  onTap: () => onAddMember(u),
                ))
          // Empty state
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  memberQuery.isNotEmpty
                      ? AppLocalizations.of(context).editTaskMembersUserNotFound
                      : availableUsers.isEmpty
                          ? AppLocalizations.of(context).subTaskNoMembers
                          : AppLocalizations.of(context).editTaskMembersAllAdded,
                  style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
                ),
              ),
            ),

          if (selectedMembers.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.info.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 15, color: AppColors.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).taskMemberAutoAdd,
                        style: TextStyle(fontSize: 12, color: AppGlass.of(context).chipInk(AppColors.info)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared small widgets
// ─────────────────────────────────────────────────────────────────────────────
class _StepTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isDark;
  const _StepTitle({required this.title, required this.subtitle, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : AppColors.textPrimary)),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(fontSize: 13, color: isDark ? AppGlass.dark.ink2 : AppColors.textSecondary, height: 1.4)),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool isDark;
  const _FieldLabel({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(label, style: TextStyle(
      fontSize: 13, fontWeight: FontWeight.w600,
      color: isDark ? Colors.white70 : AppColors.textSecondary,
    ));
  }
}

class _InputBox extends StatelessWidget {
  final bool isDark;
  final Color cardColor;
  final Widget child;
  const _InputBox({required this.isDark, required this.cardColor, required this.child});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: BorderRadius.circular(12),
      child: child,
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 15, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(fontSize: 12, color: AppGlass.of(context).chipInk(AppColors.error)))),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Priority selector
// ─────────────────────────────────────────────────────────────────────────────
class _PrioritySelector extends StatelessWidget {
  final String selected;
  final bool isDark;
  final ValueChanged<String> onSelect;
  const _PrioritySelector({required this.selected, required this.isDark, required this.onSelect});
  static const _priorities = ['low', 'medium', 'high'];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: _priorities.map((p) {
        final isActive = selected == p;
        final color = PriorityUtils.colorOf(p);
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelect(p),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: EdgeInsets.only(right: p != 'high' ? 8 : 0),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isActive
                    ? color.withValues(alpha: isDark ? 0.22 : 0.12)
                    : AppGlass.of(context).fill,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isActive ? color.withValues(alpha: 0.5)
                      : AppGlass.of(context).sep,
                  width: isActive ? 1.5 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(PriorityUtils.iconOf(p), size: 16,
                      color: isActive ? AppGlass.of(context).chipInk(color) : AppGlass.of(context).ink2),
                  const SizedBox(height: 4),
                  Text(PriorityUtils.labelOf(p), style: TextStyle(
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive ? AppGlass.of(context).chipInk(color) : AppGlass.of(context).ink2,
                  )),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Category searchable selector
// ─────────────────────────────────────────────────────────────────────────────
class _CategorySearch extends StatefulWidget {
  final List<TaskCategoryModel> categories;
  final int? selectedId;
  final bool isDark;
  final Color cardColor;
  final bool isLoading;
  final ValueChanged<int?> onChanged;
  const _CategorySearch({
    required this.categories, required this.selectedId, required this.isDark,
    required this.cardColor, required this.isLoading, required this.onChanged,
  });

  @override
  State<_CategorySearch> createState() => _CategorySearchState();
}

class _CategorySearchState extends State<_CategorySearch> {
  final _ctrl = TextEditingController();
  final _dropdownKey = GlobalKey();
  bool _isOpen = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (aglDebugEnv['AGLIFT_FORM_OPEN'] == 'category') {
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted || _isOpen) return;
        _open();
        for (final ms in [1200, 2600, 4200, 6000, 8000]) {
          Future.delayed(Duration(milliseconds: ms), () {
            if (!mounted) return;
            FocusManager.instance.primaryFocus?.unfocus();
            Future.delayed(const Duration(milliseconds: 500), () {
              final ctx = _dropdownKey.currentContext;
              if (mounted && ctx != null) {
                Scrollable.ensureVisible(ctx, alignment: 1.0, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
              }
            });
          });
        }
      });
    }
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  List<TaskCategoryModel> get _filtered => _query.isEmpty
      ? widget.categories
      : widget.categories.where((c) => c.name.toLowerCase().contains(_query.toLowerCase())).toList();

  String? get _selectedName => widget.selectedId == null
      ? null
      : widget.categories.where((c) => c.id == widget.selectedId).map((c) => c.name).firstOrNull;

  void _open() {
    setState(() => _isOpen = true);
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted && _dropdownKey.currentContext != null) {
        Scrollable.ensureVisible(
          _dropdownKey.currentContext!,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: 1.0,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  void _select(int? id) {
    setState(() { _isOpen = false; _query = ''; });
    _ctrl.clear();
    widget.onChanged(id);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return _InputBox(
        isDark: widget.isDark, cardColor: widget.cardColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            const SizedBox(width: 14, height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
            const SizedBox(width: 10),
            Text(AppLocalizations.of(context).taskLoadingCategories,
                style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
          ]),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            if (_isOpen) {
              setState(() { _isOpen = false; _ctrl.clear(); _query = ''; });
            } else {
              _open();
            }
          },
          child: _InputBox(
            isDark: widget.isDark, cardColor: widget.cardColor,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.label_outline_rounded, size: 16,
                      color: widget.selectedId != null ? AppGlass.of(context).accentInk(AppColors.primary) : AppGlass.of(context).ink2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedName ?? AppLocalizations.of(context).taskNoCategory,
                      style: TextStyle(
                        fontSize: 13,
                        color: widget.selectedId != null
                            ? (widget.isDark ? Colors.white : AppColors.textPrimary)
                            : AppGlass.of(context).ink2,
                      ),
                    ),
                  ),
                  if (widget.selectedId != null)
                    GestureDetector(
                      onTap: () => _select(null),
                      child: Icon(Icons.close_rounded, size: 16, color: AppGlass.of(context).ink2),
                    )
                  else
                    Icon(
                      _isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      size: 18, color: AppGlass.of(context).ink2,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_isOpen) ...[
          const SizedBox(height: 6),
          Container(
            key: _dropdownKey,
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: widget.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: widget.isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: widget.isDark ? 0.3 : 0.08),
                  blurRadius: 12, offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: (v) => setState(() => _query = v),
                    style: TextStyle(fontSize: 13,
                        color: widget.isDark ? Colors.white : AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).taskSearchCategory,
                      hintStyle: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
                      prefixIcon: Icon(Icons.search_rounded, size: 16, color: AppGlass.of(context).ink2),
                      filled: true,
                      fillColor: widget.isDark
                          ? Colors.white.withValues(alpha: 0.06) : AppColors.grey100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    shrinkWrap: true,
                    children: [
                      _CategoryTile(
                          label: AppLocalizations.of(context).taskNoCategory,
                          isSelected: widget.selectedId == null,
                          isDark: widget.isDark, onTap: () => _select(null), isNone: true),
                      ..._filtered.map((c) => _CategoryTile(
                          label: c.name, isSelected: widget.selectedId == c.id,
                          isDark: widget.isDark, onTap: () => _select(c.id))),
                      if (_filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(AppLocalizations.of(context).taskNoCategoryFound,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;
  final bool isNone;
  const _CategoryTile({required this.label, required this.isSelected, required this.isDark,
      required this.onTap, this.isNone = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(isNone ? Icons.remove_circle_outline_rounded : Icons.label_rounded, size: 14,
                color: isSelected ? AppGlass.of(context).accentInk(AppColors.primary) : AppGlass.of(context).ink2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? AppGlass.of(context).accentInk(AppColors.primary)
                    : isNone ? AppGlass.of(context).ink2
                    : (isDark ? Colors.white : AppColors.textPrimary),
              )),
            ),
            if (isSelected) Icon(Icons.check_rounded, size: 16, color: AppGlass.of(context).accentInk(AppColors.primary)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Date picker button
// ─────────────────────────────────────────────────────────────────────────────
class _DatePickerBtn extends StatelessWidget {
  final String label;
  final DateTime? value;
  final bool isDark;
  final Color cardColor;
  final VoidCallback onTap;
  const _DatePickerBtn({required this.label, required this.value, required this.isDark,
      required this.cardColor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: hasValue ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06) : cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasValue ? AppColors.primary.withValues(alpha: 0.4)
                : AppGlass.of(context).sep,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
                color: hasValue ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 13,
                    color: hasValue ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    hasValue ? DateFormat('d MMM yyyy', DateFormatter.localeTag).format(value!) : AppLocalizations.of(context).projectPickDate,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                      color: hasValue ? (isDark ? Colors.white : AppColors.textPrimary) : AppGlass.of(context).ink2,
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

String _hhmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

int _minutesOf(TimeOfDay t) => t.hour * 60 + t.minute;

class _TimePickerBtn extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final bool isDark;
  final VoidCallback onTap;
  const _TimePickerBtn({required this.label, required this.time, required this.isDark,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = _hhmm(time);
    return Semantics(
      button: true,
      label: '$label $text',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(Icons.access_time_rounded, size: 13, color: AppGlass.of(context).chipInk(AppColors.primary)),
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

// ─────────────────────────────────────────────────────────────────────────────
// Member chip & user tile
// ─────────────────────────────────────────────────────────────────────────────
class _MemberChip extends StatelessWidget {
  final TaskMemberModel member;
  final bool isDark;
  final VoidCallback onRemove;
  const _MemberChip({required this.member, required this.isDark, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MiniAvatar(name: member.name),
          const SizedBox(width: 6),
          Text(member.name, style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: AppGlass.of(context).chipInk(AppColors.primary))),
          const SizedBox(width: 6),
          GestureDetector(
              onTap: onRemove,
              child: Icon(Icons.close_rounded, size: 14, color: AppGlass.of(context).chipInk(AppColors.primary))),
        ],
      ),
    );
  }
}

class _UserResultTile extends StatelessWidget {
  final TaskMemberModel member;
  final bool isDark;
  final Color cardColor;
  final VoidCallback onTap;
  const _UserResultTile({required this.member, required this.isDark,
      required this.cardColor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassSurface(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            _MiniAvatar(name: member.name, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.name, style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.textPrimary)),
                  if (member.email != null)
                    Text(member.email!, style: TextStyle(
                        fontSize: 11, color: AppGlass.of(context).ink2)),
                ],
              ),
            ),
            Icon(Icons.add_circle_outline_rounded, size: 20, color: AppGlass.of(context).accentInk(AppColors.primary)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Label searchable dropdown — multi-select
// ─────────────────────────────────────────────────────────────────────────────
class _LabelSearch extends StatefulWidget {
  final List<LabelModel> labels;
  final List<int> selectedIds;
  final bool isDark;
  final Color cardColor;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<int> onToggle;

  const _LabelSearch({
    required this.labels, required this.selectedIds, required this.isDark,
    required this.cardColor, required this.isLoading, required this.error,
    required this.onRetry, required this.onToggle,
  });

  @override
  State<_LabelSearch> createState() => _LabelSearchState();
}

class _LabelSearchState extends State<_LabelSearch> {
  final _ctrl = TextEditingController();
  final _dropdownKey = GlobalKey();
  bool _isOpen = false;
  String _query = '';

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _open() {
    setState(() => _isOpen = true);
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted && _dropdownKey.currentContext != null) {
        Scrollable.ensureVisible(
          _dropdownKey.currentContext!,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: 1.0,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  static Color _parseColor(String hex) {
    try {
      final clean = hex.replaceFirst('#', '');
      final value = int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
      return Color(value);
    } catch (_) {
      return AppColors.primary;
    }
  }

  List<LabelModel> get _filtered => _query.isEmpty
      ? widget.labels
      : widget.labels.where((l) => l.labelName.toLowerCase().contains(_query.toLowerCase())).toList();

  List<LabelModel> get _selectedLabels =>
      widget.labels.where((l) => widget.selectedIds.contains(l.id)).toList();

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return _InputBox(
        isDark: widget.isDark, cardColor: widget.cardColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            const SizedBox(width: 14, height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
            const SizedBox(width: 10),
            Text(AppLocalizations.of(context).labelLoading, style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
          ]),
        ),
      );
    }

    if (widget.error != null && widget.labels.isEmpty) {
      return Row(
        children: [
          const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.warning),
          const SizedBox(width: 6),
          Expanded(child: Text(widget.error!,
              style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2))),
          TextButton(
            onPressed: widget.onRetry,
            child: Text(AppLocalizations.of(context).retry,
                style: TextStyle(fontSize: 12, color: AppGlass.of(context).accentInk(AppColors.primary))),
          ),
        ],
      );
    }

    if (widget.labels.isEmpty) {
      return Text(AppLocalizations.of(context).labelEmpty,
        style: TextStyle(fontSize: 12,
            color: widget.isDark ? Colors.white.withValues(alpha: 0.4) : AppColors.textSecondary));
    }

    final selected = _selectedLabels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selected.isNotEmpty) ...[
          Wrap(
            spacing: 6, runSpacing: 6,
            children: selected.map((label) {
              final color = _parseColor(label.color);
              return _LabelPill(label: label, color: color, isDark: widget.isDark,
                  onRemove: () => widget.onToggle(label.id));
            }).toList(),
          ),
          const SizedBox(height: 8),
        ],
        GestureDetector(
          onTap: () {
            if (_isOpen) {
              setState(() { _isOpen = false; _ctrl.clear(); _query = ''; });
            } else {
              _open();
            }
          },
          child: _InputBox(
            isDark: widget.isDark, cardColor: widget.cardColor,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.sell_outlined, size: 16,
                      color: selected.isNotEmpty ? AppGlass.of(context).accentInk(AppColors.primary) : AppGlass.of(context).ink2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selected.isEmpty ? AppLocalizations.of(context).editTaskLabelHint : AppLocalizations.of(context).editTaskLabelAddMore,
                      style: TextStyle(
                        fontSize: 13,
                        color: selected.isNotEmpty
                            ? (widget.isDark ? Colors.white.withValues(alpha: 0.7) : AppColors.textSecondary)
                            : AppGlass.of(context).ink2,
                      ),
                    ),
                  ),
                  Icon(
                    _isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    size: 18, color: AppGlass.of(context).ink2,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_isOpen) ...[
          const SizedBox(height: 6),
          Container(
            key: _dropdownKey,
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: widget.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: widget.isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.grey200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: widget.isDark ? 0.3 : 0.08),
                  blurRadius: 12, offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: (v) => setState(() => _query = v),
                    style: TextStyle(fontSize: 13,
                        color: widget.isDark ? Colors.white : AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).editTaskLabelSearch,
                      hintStyle: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
                      prefixIcon: Icon(Icons.search_rounded, size: 16, color: AppGlass.of(context).ink2),
                      filled: true,
                      fillColor: widget.isDark
                          ? Colors.white.withValues(alpha: 0.06) : AppColors.grey100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    shrinkWrap: true,
                    children: [
                      ..._filtered.map((label) {
                        final isSelected = widget.selectedIds.contains(label.id);
                        final color = _parseColor(label.color);
                        return _LabelTile(label: label, color: color, isSelected: isSelected,
                            isDark: widget.isDark, onTap: () => widget.onToggle(label.id));
                      }),
                      if (_filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(AppLocalizations.of(context).labelNotFound, textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppGlass.of(context).ink2)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _LabelPill extends StatelessWidget {
  final LabelModel label;
  final Color color;
  final bool isDark;
  final VoidCallback onRemove;
  const _LabelPill({required this.label, required this.color, required this.isDark, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label.labelName, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: AppGlass.of(context).chipInk(color))),
          const SizedBox(width: 5),
          GestureDetector(onTap: onRemove,
              child: Icon(Icons.close_rounded, size: 13, color: AppGlass.of(context).chipInk(color).withValues(alpha: 0.7))),
        ],
      ),
    );
  }
}

class _LabelTile extends StatelessWidget {
  final LabelModel label;
  final Color color;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;
  const _LabelTile({required this.label, required this.color, required this.isSelected,
      required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(width: 10, height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label.labelName, style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? (isDark ? Colors.white : AppColors.textPrimary)
                    : (isDark ? Colors.white.withValues(alpha: 0.8) : AppColors.textPrimary),
              )),
            ),
            if (isSelected) Icon(Icons.check_rounded, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}

class _MiniAvatar extends StatelessWidget {
  final String name;
  final double size;
  const _MiniAvatar({required this.name, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.primaryLight, AppColors.primaryDark],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
