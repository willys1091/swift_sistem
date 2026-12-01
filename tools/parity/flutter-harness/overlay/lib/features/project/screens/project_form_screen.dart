import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/features/permission/models/access_rules.dart';
import 'package:sistem_aglift/features/project/models/project_model.dart';
import 'package:sistem_aglift/features/project/providers/project_provider.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/html_text.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Step metadata
// ─────────────────────────────────────────────────────────────────────────────
class _StepMeta {
  final IconData icon;
  final bool skippable;
  const _StepMeta({required this.icon, this.skippable = false});
}

const _kSteps = [
  _StepMeta(icon: Icons.edit_note_rounded),
  _StepMeta(icon: Icons.account_balance_wallet_rounded, skippable: true),
  _StepMeta(icon: Icons.people_alt_rounded, skippable: true),
];

// ─────────────────────────────────────────────────────────────────────────────
// Main Screen
// ─────────────────────────────────────────────────────────────────────────────
class ProjectFormScreen extends StatefulWidget {
  final ProjectModel? existing;

  const ProjectFormScreen({super.key, this.existing});

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> {
  final _pageCtrl = PageController();
  int _step = 0;

  // ── Step 1 — Info ────────────────────────────────────────────────────────────
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _summaryCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  DateTime? _startDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  DateTime? _deadline;
  bool _withoutDeadline = false;

  // ── Step 2 — Budget ──────────────────────────────────────────────────────────
  final _budgetCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _currencyCtrl = TextEditingController();

  // ── Step 3 — Anggota ─────────────────────────────────────────────────────────
  final List<ProjectMemberModel> _selectedMembers = [];
  final _memberSearchCtrl = TextEditingController();
  String _memberQuery = '';

  // ── Shared state ─────────────────────────────────────────────────────────────
  int? _createdProjectId;
  bool _isBusy = false;
  String? _errorMsg;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final debugStep = int.tryParse(aglDebugEnv['AGLIFT_FORM_STEP'] ?? '');
    if (debugStep != null) {
      Future.delayed(const Duration(seconds: 3), () { if (mounted) _goToStep(debugStep); });
    }
    if (aglDebugEnv['AGLIFT_FORM_PICK'] == '1') {
      Future.delayed(const Duration(seconds: 5), () {
        if (!mounted) return;
        final avail = context.read<ProjectProvider>().availableUsers;
        if (avail.isNotEmpty && _selectedMembers.isEmpty) setState(() => _selectedMembers.add(avail.first));
      });
    }
    final p = widget.existing;
    if (p == null) return;
    _createdProjectId = p.id;
    _nameCtrl.text = p.projectName;
    _codeCtrl.text = p.projectShortCode ?? '';
    _summaryCtrl.text = htmlToPlainText(p.projectSummary);
    _notesCtrl.text = htmlToPlainText(p.notes);
    _startDate = p.startDate;
    final time = (p.startTime ?? '').split(':');
    if (time.length >= 2) {
      final h = int.tryParse(time[0]);
      final m = int.tryParse(time[1]);
      if (h != null && m != null) _startTime = TimeOfDay(hour: h, minute: m);
    }
    _deadline = p.deadline;
    _withoutDeadline = p.deadline == null;
    String plainNumber(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
    if (p.projectBudget != null) _budgetCtrl.text = plainNumber(p.projectBudget!);
    if (p.hoursAllocated != null) _hoursCtrl.text = plainNumber(p.hoursAllocated!);
    _currencyCtrl.text = p.currencyCode ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ProjectProvider>().fetchAvailableUsers(p.id);
    });
  }

  static double? _parseAmount(String text) {
    var t = text.trim().replaceAll(' ', '');
    if (t.isEmpty) return null;
    if (t.contains(',')) {
      t = t.replaceAll('.', '').replaceAll(',', '.');
    } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
      t = t.replaceAll('.', '');
    }
    return double.tryParse(t);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _summaryCtrl.dispose();
    _notesCtrl.dispose();
    _budgetCtrl.dispose();
    _hoursCtrl.dispose();
    _currencyCtrl.dispose();
    _memberSearchCtrl.dispose();
    super.dispose();
  }

  // ── Navigation ───────────────────────────────────────────────────────────────
  void _goToStep(int step) {
    setState(() {
      _step = step;
      _errorMsg = null;
    });
    _pageCtrl.animateToPage(step,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic);
  }

  void _goBack() {
    if (_step > 0) _goToStep(_step - 1);
  }

  // ── Step actions ─────────────────────────────────────────────────────────────

  /// Step 1 → validate → move to budget (no API call yet).
  void _nextFromInfo() {
    setState(() => _errorMsg = null);

    final l10n = AppLocalizations.of(context);
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = l10n.projectNameRequired);
      return;
    }
    if (_startDate == null) {
      setState(() => _errorMsg = l10n.projectStartRequired);
      return;
    }
    if (!_withoutDeadline && _deadline == null) {
      setState(() => _errorMsg = l10n.projectDeadlineRequired);
      return;
    }
    _goToStep(1);
  }

  /// Step 2 → validate budget → create or update project → fetch available users → step 3.
  Future<void> _nextFromBudget() async {
    setState(() => _errorMsg = null);

    final l10n = AppLocalizations.of(context);
    final budgetText = _budgetCtrl.text.trim();
    final hoursText = _hoursCtrl.text.trim();
    final budget = _parseAmount(budgetText);
    final hours = _parseAmount(hoursText);
    if (budgetText.isNotEmpty && budget == null) {
      setState(() => _errorMsg = l10n.projectBudgetInvalid);
      return;
    }
    if (hoursText.isNotEmpty && hours == null) {
      setState(() => _errorMsg = l10n.projectHoursInvalid);
      return;
    }

    setState(() => _isBusy = true);

    final fmt = DateFormat('dd-MM-yyyy');
    final timeFmt =
        '${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')}:00';

    final data = <String, dynamic>{
      'project_name': _nameCtrl.text.trim(),
      'start_date': fmt.format(_startDate!),
      'start_time': timeFmt,
      'without_deadline': _withoutDeadline ? 1 : 0,
      if (_deadline != null) 'deadline': fmt.format(_deadline!),
      if (_codeCtrl.text.trim().isNotEmpty)
        'project_short_code': _codeCtrl.text.trim(),
      if (_isEdit || _summaryCtrl.text.trim().isNotEmpty)
        'project_summary': editedHtml(widget.existing?.projectSummary, _summaryCtrl.text.trim()),
      if (_isEdit || _notesCtrl.text.trim().isNotEmpty)
        'notes': editedHtml(widget.existing?.notes, _notesCtrl.text.trim()),
      'project_budget': ?budget,
      'hours_allocated': ?hours,
      if (_currencyCtrl.text.trim().isNotEmpty)
        'currency_code': _currencyCtrl.text.trim().toUpperCase(),
    };

    final provider = context.read<ProjectProvider>();

    if (_createdProjectId != null) {
      // Project already created — update instead of create
      final (ok, errMsg) =
          await provider.updateProject(_createdProjectId!, data);
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _isBusy = false;
          _errorMsg = errMsg ?? l10n.projectUpdateFailed;
        });
        return;
      }
      setState(() => _isBusy = false);
      _goToStep(2);
      return;
    }

    final (ok, projectId, errMsg) = await provider.createProject(data);
    if (!mounted) return;

    if (!ok || projectId == null) {
      setState(() {
        _isBusy = false;
        _errorMsg = errMsg ?? l10n.projectCreateFailed;
      });
      return;
    }

    _createdProjectId = projectId;
    await provider.fetchAvailableUsers(projectId);
    if (!mounted) return;

    setState(() => _isBusy = false);
    _goToStep(2);
  }

  /// Step 3 → add members → close.
  Future<void> _finish({bool skipMembers = false}) async {
    if (!skipMembers &&
        _selectedMembers.isNotEmpty &&
        _createdProjectId != null) {
      setState(() => _isBusy = true);
      final added = await context.read<ProjectProvider>().addMembers(
            _createdProjectId!,
            _selectedMembers.map((m) => m.id).toList(),
          );
      if (!mounted) return;
      if (!added) {
        setState(() {
          _isBusy = false;
          _errorMsg = AppLocalizations.of(context).projectAddMembersFailed;
        });
        return;
      }
      setState(() => _isBusy = false);
    }

    if (_isEdit) {
      final provider = context.read<ProjectProvider>();
      provider.fetchProjectDetail(widget.existing!.id);
      provider.fetchProjects();
    }
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Text(_isEdit
                ? AppLocalizations.of(context).projectUpdatedSuccess
                : AppLocalizations.of(context).projectCreatedSuccess),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _onClose() async {
    if (_createdProjectId != null && !_isEdit) {
      final l10n = AppLocalizations.of(context);
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.projectCloseTitle),
          content: Text(l10n.projectCloseCreatedBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.back),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.projectCloseConfirm,
                  style: TextStyle(color: AppGlass.of(context).textInk(AppColors.error))),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      Navigator.pop(context);
      return;
    }
    Navigator.pop(context);
  }

  // ── Date / Time pickers ──────────────────────────────────────────────────────
  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    // Deadline can't be before start date
    final firstDate = isStart ? DateTime(2020) : (_startDate ?? now);
    final initial = isStart
        ? (_startDate ?? now)
        : (_deadline ?? (_startDate ?? now));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(2035),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).brightness == Brightness.dark
              ? const ColorScheme.dark(
                  primary: AppColors.primary, onPrimary: Colors.white)
              : const ColorScheme.light(
                  primary: AppColors.primary, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        // Clear deadline if it's now before the new start date
        if (_deadline != null && _deadline!.isBefore(picked)) {
          _deadline = null;
        }
      } else {
        _deadline = picked;
      }
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).brightness == Brightness.dark
              ? const ColorScheme.dark(
                  primary: AppColors.primary, onPrimary: Colors.white)
              : const ColorScheme.light(
                  primary: AppColors.primary, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _startTime = picked);
  }

  // ── Build ────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onClose();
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
            onPressed: _onClose,
          ),
          title: Text(
            _isEdit ? AppLocalizations.of(context).projectEdit : AppLocalizations.of(context).projectCreate,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
        body: Column(
          children: [
            // Thin progress bar
            SizedBox(
              height: 3,
              child: LinearProgressIndicator(
                value: (_step + 1) / _kSteps.length,
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : AppColors.grey200,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.primary),
                borderRadius: BorderRadius.zero,
              ),
            ),

            _StepBar(currentStep: _step, isDark: isDark),

            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: _errorMsg != null
                  ? _ErrorBanner(message: _errorMsg!)
                  : const SizedBox.shrink(),
            ),

            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  // Step 1
                  _StepInfo(
                    nameCtrl: _nameCtrl,
                    codeCtrl: _codeCtrl,
                    summaryCtrl: _summaryCtrl,
                    notesCtrl: _notesCtrl,
                    startDate: _startDate,
                    startTime: _startTime,
                    deadline: _deadline,
                    withoutDeadline: _withoutDeadline,
                    isDark: isDark,
                    onPickDate: _pickDate,
                    onPickTime: _pickTime,
                    onToggleDeadline: (v) =>
                        setState(() => _withoutDeadline = v),
                  ),
                  // Step 2
                  _StepBudget(
                    budgetCtrl: _budgetCtrl,
                    hoursCtrl: _hoursCtrl,
                    currencyCtrl: _currencyCtrl,
                    isDark: isDark,
                  ),
                  // Step 3
                  _StepMembers(
                    searchCtrl: _memberSearchCtrl,
                    query: _memberQuery,
                    selected: List.from(_selectedMembers),
                    isDark: isDark,
                    canAdd: AccessRules.of(context)
                        .canAddProjectMembers(widget.existing),
                    onQueryChanged: (q) =>
                        setState(() => _memberQuery = q),
                    onAdd: (m) {
                      if (!_selectedMembers.any((s) => s.id == m.id)) {
                        setState(() => _selectedMembers.add(m));
                      }
                    },
                    onRemove: (id) => setState(
                        () => _selectedMembers
                            .removeWhere((m) => m.id == id)),
                  ),
                ],
              ),
            ),

            _BottomNav(
              step: _step,
              isBusy: _isBusy,
              isDark: isDark,
              isUpdate: _createdProjectId != null,
              onBack: _step > 0 && !_isBusy ? _goBack : null,
              onNext: _isBusy
                  ? null
                  : switch (_step) {
                      0 => _nextFromInfo,
                      1 => _nextFromBudget,
                      _ => () => _finish(),
                    },
              // "Lewati" only on Budget step — last step has no skip button
              onSkip: _step == 1 && !_isBusy ? _nextFromBudget : null,
              isLast: _step == _kSteps.length - 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step 1 — Info
// ─────────────────────────────────────────────────────────────────────────────
class _StepInfo extends StatelessWidget {
  final TextEditingController nameCtrl;
  final TextEditingController codeCtrl;
  final TextEditingController summaryCtrl;
  final TextEditingController notesCtrl;
  final DateTime? startDate;
  final TimeOfDay startTime;
  final DateTime? deadline;
  final bool withoutDeadline;
  final bool isDark;
  final void Function(bool) onPickDate;
  final VoidCallback onPickTime;
  final ValueChanged<bool> onToggleDeadline;

  const _StepInfo({
    required this.nameCtrl,
    required this.codeCtrl,
    required this.summaryCtrl,
    required this.notesCtrl,
    required this.startDate,
    required this.startTime,
    required this.deadline,
    required this.withoutDeadline,
    required this.isDark,
    required this.onPickDate,
    required this.onPickTime,
    required this.onToggleDeadline,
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
            title: AppLocalizations.of(context).projectBasicInfo,
            subtitle: AppLocalizations.of(context).projectBasicInfoSubtitle,
            isDark: isDark,
          ),
          const SizedBox(height: 20),

          _FieldLabel(label: AppLocalizations.of(context).projectNameLabel, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark,
            cardColor: cardColor,
            child: TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).projectNameHint,
                hintStyle:
                    TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),

          const SizedBox(height: 14),

          _FieldLabel(label: AppLocalizations.of(context).projectCodeLabel, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark,
            cardColor: cardColor,
            child: TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).projectCodeHint,
                hintStyle:
                    TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),

          const SizedBox(height: 14),

          _FieldLabel(label: AppLocalizations.of(context).projectStartLabel, isDark: isDark),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _DateBtn(
                  label: AppLocalizations.of(context).projectPickDate,
                  value: startDate,
                  isDark: isDark,
                  cardColor: cardColor,
                  onTap: () => onPickDate(true),
                ),
              ),
              const SizedBox(width: 10),
              _TimeBtn(
                  time: startTime,
                  isDark: isDark,
                  cardColor: cardColor,
                  onTap: onPickTime),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              _FieldLabel(label: AppLocalizations.of(context).projectDeadlineLabel, isDark: isDark),
              const Spacer(),
              Text(
                AppLocalizations.of(context).projectNoDeadline,
                style: TextStyle(
                    fontSize: 12,
                    color:
                        isDark ? Colors.white60 : AppColors.textSecondary),
              ),
              const SizedBox(width: 4),
              Transform.scale(
                scale: 0.8,
                child: Switch(
                  value: withoutDeadline,
                  onChanged: onToggleDeadline,
                  activeThumbColor: AppColors.primary,
                  activeTrackColor:
                      AppColors.primary.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
          if (!withoutDeadline) ...[
            const SizedBox(height: 6),
            _DateBtn(
              label: AppLocalizations.of(context).projectPickDate,
              value: deadline,
              isDark: isDark,
              cardColor: cardColor,
              onTap: () => onPickDate(false),
            ),
          ],

          const SizedBox(height: 14),

          _FieldLabel(label: AppLocalizations.of(context).projectSummaryLabel, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark,
            cardColor: cardColor,
            child: TextField(
              controller: summaryCtrl,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 3,
              minLines: 2,
              style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).projectSummaryHint,
                hintStyle:
                    TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),

          const SizedBox(height: 14),

          _FieldLabel(label: AppLocalizations.of(context).projectNotesLabel, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark,
            cardColor: cardColor,
            child: TextField(
              controller: notesCtrl,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 3,
              minLines: 2,
              style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).projectNoteHint,
                hintStyle:
                    TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step 2 — Budget
// ─────────────────────────────────────────────────────────────────────────────
class _StepBudget extends StatelessWidget {
  final TextEditingController budgetCtrl;
  final TextEditingController hoursCtrl;
  final TextEditingController currencyCtrl;
  final bool isDark;

  const _StepBudget({
    required this.budgetCtrl,
    required this.hoursCtrl,
    required this.currencyCtrl,
    required this.isDark,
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
            title: AppLocalizations.of(context).projectBudgetSection,
            subtitle: AppLocalizations.of(context).projectBudgetSubtitle,
            isDark: isDark,
          ),
          const SizedBox(height: 24),

          // Budget amount + currency side by side
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel(label: AppLocalizations.of(context).projectBudgetLabel, isDark: isDark),
                    const SizedBox(height: 6),
                    _InputBox(
                      isDark: isDark,
                      cardColor: cardColor,
                      child: TextField(
                        controller: budgetCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]')),
                        ],
                        style: TextStyle(
                            fontSize: 14,
                            color: isDark
                                ? Colors.white
                                : AppColors.textPrimary),
                        decoration: InputDecoration(
                          hintText: '0',
                          hintStyle: TextStyle(
                              fontSize: 14, color: AppGlass.of(context).ink2),
                          prefixIcon: Icon(Icons.payments_outlined,
                              size: 18, color: AppGlass.of(context).ink2),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 4, vertical: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel(label: AppLocalizations.of(context).projectCurrencyLabel, isDark: isDark),
                    const SizedBox(height: 6),
                    _InputBox(
                      isDark: isDark,
                      cardColor: cardColor,
                      child: TextField(
                        controller: currencyCtrl,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 3,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white
                                : AppColors.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'IDR',
                          hintStyle: TextStyle(
                              fontSize: 14, color: AppGlass.of(context).ink2),
                          border: InputBorder.none,
                          counterText: '',
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Hours allocated
          _FieldLabel(label: AppLocalizations.of(context).projectHoursLabel, isDark: isDark),
          const SizedBox(height: 6),
          _InputBox(
            isDark: isDark,
            cardColor: cardColor,
            child: TextField(
              controller: hoursCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).projectHoursHint,
                hintStyle:
                    TextStyle(fontSize: 14, color: AppGlass.of(context).ink2),
                prefixIcon: Icon(Icons.schedule_rounded,
                    size: 18, color: AppGlass.of(context).ink2),
                suffixText: AppLocalizations.of(context).hoursUnit,
                suffixStyle:
                    TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Info note
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: AppColors.info.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 15, color: AppColors.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).projectBudgetOptionalHint(AppLocalizations.of(context).skip),
                    style: const TextStyle(fontSize: 12, color: AppColors.info),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Step 3 — Tambah Anggota
// ─────────────────────────────────────────────────────────────────────────────
class _StepMembers extends StatelessWidget {
  final TextEditingController searchCtrl;
  final String query;
  final List<ProjectMemberModel> selected;
  final bool isDark;
  final bool canAdd;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<ProjectMemberModel> onAdd;
  final ValueChanged<int> onRemove;

  const _StepMembers({
    required this.searchCtrl,
    required this.query,
    required this.selected,
    required this.isDark,
    required this.canAdd,
    required this.onQueryChanged,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = AppGlass.of(context).fill;

    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final available = provider.availableUsers
            .where((u) =>
                query.isEmpty ||
                u.name.toLowerCase().contains(query.toLowerCase()))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _StepTitle(
                title: AppLocalizations.of(context).projectAddMember,
                subtitle:
                    AppLocalizations.of(context).projectAddMemberSubtitle,
                isDark: isDark,
              ),
            ),
            const SizedBox(height: 12),

            if (canAdd)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _InputBox(
                  isDark: isDark,
                  cardColor: cardColor,
                  child: TextField(
                    controller: searchCtrl,
                    onChanged: onQueryChanged,
                    style: TextStyle(
                        fontSize: 14,
                        color:
                            isDark ? Colors.white : AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).projectSearchMember,
                      hintStyle: TextStyle(
                          fontSize: 14, color: AppGlass.of(context).ink2),
                      prefixIcon: Icon(Icons.search_rounded,
                          size: 18, color: AppGlass.of(context).ink2),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 13),
                    ),
                  ),
                ),
              ),

            if (selected.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: selected.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final m = selected[i];
                    return Chip(
                      label: Text(m.name,
                          style: const TextStyle(fontSize: 12)),
                      deleteIcon:
                          const Icon(Icons.close_rounded, size: 14),
                      onDeleted: () => onRemove(m.id),
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.1),
                      side: BorderSide(
                          color:
                              AppColors.primary.withValues(alpha: 0.3)),
                      labelStyle:
                          TextStyle(color: AppGlass.of(context).chipInk(AppColors.primary)),
                      deleteIconColor: AppGlass.of(context).chipInk(AppColors.primary),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
            ],

            const SizedBox(height: 8),

            Expanded(
              child: !canAdd
                  ? Center(
                      child: Text(
                        AppLocalizations.of(context).accessDenied,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13,
                            color: AppGlass.of(context).ink2),
                      ),
                    )
                  : provider.isLoadingAvailable
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary))
                  : available.isEmpty
                      ? Center(
                          child: Text(
                            query.isEmpty
                                ? AppLocalizations.of(context).subTaskNoMembers
                                : AppLocalizations.of(context).editTaskMembersUserNotFound,
                            style: TextStyle(
                                fontSize: 13,
                                color: AppGlass.of(context).ink2),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                              16, 0, 16, 24),
                          itemCount: available.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final m = available[i];
                            final isSelected =
                                selected.any((s) => s.id == m.id);
                            return _MemberTile(
                              member: m,
                              isSelected: isSelected,
                              isDark: isDark,
                              cardColor: cardColor,
                              onTap: () => isSelected
                                  ? onRemove(m.id)
                                  : onAdd(m),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }
}

class _MemberTile extends StatelessWidget {
  final ProjectMemberModel member;
  final bool isSelected;
  final bool isDark;
  final Color cardColor;
  final VoidCallback onTap;

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return parts.isNotEmpty ? parts[0][0].toUpperCase() : '?';
  }

  const _MemberTile({
    required this.member,
    required this.isSelected,
    required this.isDark,
    required this.cardColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.08)
              : cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.4)
                : AppGlass.of(context).sep,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isSelected
                      ? [AppColors.primary, AppColors.primaryDark]
                      : [AppColors.grey300, AppColors.grey400],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                _initials(member.name),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? Colors.white
                      : AppGlass.of(context).ink2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppGlass.of(context).chipInk(AppColors.primary)
                          : isDark
                              ? Colors.white
                              : AppColors.textPrimary,
                    ),
                  ),
                  if (member.email != null)
                    Text(
                      member.email!,
                      style: TextStyle(
                          fontSize: 11, color: AppGlass.of(context).ink2),
                    ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: isSelected
                  ? Icon(Icons.check_circle_rounded,
                      key: const ValueKey('chk'),
                      color: AppGlass.of(context).chipInk(AppColors.primary),
                      size: 20)
                  : Icon(Icons.add_circle_outline_rounded,
                      key: const ValueKey('add'),
                      color: isDark
                          ? Colors.white24
                          : AppColors.grey300,
                      size: 20),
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
  const _StepBar({required this.currentStep, required this.isDark});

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
                isDark: isDark),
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
  const _StepCircle(
      {required this.index,
      required this.current,
      required this.meta,
      required this.isDark});

  String _stepLabel(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    switch (i) {
      case 0:
        return l10n.projectBasicInfo;
      case 1:
        return l10n.projectBudgetSection;
      case 2:
        return l10n.taskMembers;
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDone = index < current;
    final isActive = index == current;
    final isFuture = index > current;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Outer ring glow for active step
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: isActive ? 50 : 34,
          height: isActive ? 50 : 34,
          decoration: isActive
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    width: 3,
                  ),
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
                color: isDone
                    ? AppColors.success
                    : isFuture
                        ? (isDark
                            ? const Color(0xFF2A2A44)
                            : AppColors.grey100)
                        : null,
                border: isFuture
                    ? Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.15)
                            : AppColors.grey300)
                    : null,
                boxShadow: isActive
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.45),
                            blurRadius: 12,
                            offset: const Offset(0, 4))
                      ]
                    : null,
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: isDone
                      ? const Icon(Icons.check_rounded,
                          color: Colors.white,
                          size: 16,
                          key: ValueKey('done'))
                      : Icon(meta.icon,
                          size: isActive ? 20 : 16,
                          color: isActive
                              ? Colors.white
                              : isFuture
                                  ? AppGlass.of(context).ink2
                                  : Colors.white,
                          key: ValueKey('icon$index')),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _stepLabel(context, index),
          style: TextStyle(
            fontSize: 10,
            fontWeight:
                index == current ? FontWeight.w700 : FontWeight.w400,
            color: index == current
                ? AppGlass.of(context).accentInk(AppColors.primary)
                : index < current
                    ? AppGlass.of(context).textInk(AppColors.success)
                    : AppGlass.of(context).ink2,
          ),
        ),
        if (meta.skippable)
          Text(
            '(${AppLocalizations.of(context).optional.toLowerCase()})',
            style: TextStyle(
              fontSize: 9,
              color: AppGlass.of(context).ink2,
            ),
          ),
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
          gradient: filled
              ? const LinearGradient(
                  colors: [AppColors.success, AppColors.primary])
              : null,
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
          if (onBack != null)
            OutlinedButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 13),
              label: Text(AppLocalizations.of(context).back,
                  style: const TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppGlass.of(context).ink2,
                side: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.15)
                        : AppColors.grey300),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            )
          else
            const SizedBox(width: 4),

          const Spacer(),

          if (onSkip != null) ...[
            TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                foregroundColor: AppGlass.of(context).ink2,
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
              ),
              child: Text(AppLocalizations.of(context).skip,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500)),
            ),
            const SizedBox(width: 8),
          ],

          FilledButton.icon(
            onPressed: onNext,
            icon: isBusy
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Icon(
                    isLast
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                    size: 16),
            label: Text(
              isBusy
                  ? AppLocalizations.of(context).processing
                  : isLast
                      ? AppLocalizations.of(context).done
                      : step == 1
                          ? (isUpdate ? AppLocalizations.of(context).updateAndContinue : AppLocalizations.of(context).createAndContinue)
                          : AppLocalizations.of(context).next,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: isLast ? AppColors.success : AppColors.primary,
              foregroundColor: AppGlass.labelOn(
                  context, isLast ? AppColors.success : AppColors.primary),
              padding: const EdgeInsets.symmetric(
                  horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared helper widgets
// ─────────────────────────────────────────────────────────────────────────────
class _StepTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isDark;
  const _StepTitle(
      {required this.title, required this.subtitle, required this.isDark});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
              )),
          const SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 12, color: AppGlass.of(context).ink2)),
        ],
      );
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool isDark;
  const _FieldLabel({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white70 : AppColors.textSecondary,
        ),
      );
}

class _InputBox extends StatelessWidget {
  final bool isDark;
  final Color cardColor;
  final Widget child;
  const _InputBox(
      {required this.isDark, required this.cardColor, required this.child});

  @override
  Widget build(BuildContext context) => GlassSurface(
    borderRadius: BorderRadius.circular(12),
    child: child,
  );
}

class _DateBtn extends StatelessWidget {
  final String label;
  final DateTime? value;
  final bool isDark;
  final Color cardColor;
  final VoidCallback onTap;

  const _DateBtn({
    required this.label,
    required this.value,
    required this.isDark,
    required this.cardColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode == 'id'
        ? 'id_ID'
        : 'en_US';
    final text = value != null
        ? DateFormat('d MMM yyyy', locale).format(value!)
        : label;
    final hasValue = value != null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF22223A) : AppColors.grey100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasValue
                ? AppColors.primary.withValues(alpha: 0.4)
                : isDark
                    ? const Color(0xFF30305A)
                    : AppColors.grey300,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_rounded,
                size: 15,
                color: hasValue
                    ? AppGlass.of(context).accentInk(AppColors.primary)
                    : AppGlass.of(context).ink2),
            const SizedBox(width: 8),
            Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: hasValue
                    ? (isDark ? Colors.white : AppColors.textPrimary)
                    : AppGlass.of(context).ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeBtn extends StatelessWidget {
  final TimeOfDay time;
  final bool isDark;
  final Color cardColor;
  final VoidCallback onTap;

  const _TimeBtn({
    required this.time,
    required this.isDark,
    required this.cardColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF22223A) : AppColors.grey100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.access_time_rounded,
                size: 15, color: AppGlass.of(context).accentInk(AppColors.primary)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 16, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}
