import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/my_task/widgets/priority_utils.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/debug_env.dart';

String taskSortOrderLabel(AppLocalizations l10n, String sort, String order) {
  final asc = order == 'asc';
  return switch (sort) {
    'heading' => asc ? l10n.filterOrderAZ : l10n.filterOrderZA,
    'due_date' => asc ? l10n.filterOrderSoonest : l10n.filterOrderLatest,
    _ => asc ? l10n.filterSortOldest : l10n.filterSortNewest,
  };
}

/// Buka dengan [showTaskFilterSheet].
Future<void> showTaskFilterSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<MyTaskProvider>(),
      child: const _TaskFilterSheet(),
    ),
  );
}

class _TaskFilterSheet extends StatefulWidget {
  const _TaskFilterSheet();

  @override
  State<_TaskFilterSheet> createState() => _TaskFilterSheetState();
}

class _TaskFilterSheetState extends State<_TaskFilterSheet> {
  late TaskFilter _draft;

  @override
  void initState() {
    super.initState();
    _draft = context.read<MyTaskProvider>().filter;
    // Fetch categories setelah frame selesai dibangun
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MyTaskProvider>().fetchCategories();
    });
  }

  void _apply() {
    context.read<MyTaskProvider>().applyFilter(_draft);
    Navigator.pop(context);
  }

  void _reset() {
    setState(() => _draft = TaskFilter(
          boardColumnSlug: _draft.boardColumnSlug,
          search: _draft.search,
          scope: _draft.scope,
          due: _draft.due,
          dueDays: _draft.dueDays,
        ));
  }

  int get _sheetActiveCount =>
      _draft.activeCount -
      (_draft.boardColumnSlug != null ? 1 : 0) -
      (_draft.scope != null || _draft.due != null ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppGlass.of(context).fill;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => GlassSurface(
        fill: AppGlass.of(context).sheet,
        blur: 30,
        elevated: false,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        child: Column(
          children: [
            // ── Handle ────────────────────────────────────────────────
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.15)
                    : AppColors.grey300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // ── Header ────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
              child: Row(
                children: [
                  Text(
                    AppLocalizations.of(context).filterTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  // Badge jumlah filter aktif
                  if (_sheetActiveCount > 0)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color:
                                AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        AppLocalizations.of(context).filterActiveCount(_sheetActiveCount),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppGlass.of(context).chipInk(AppColors.primary),
                        ),
                      ),
                    ),
                  TextButton(
                    onPressed: _reset,
                    child: Text(
                      AppLocalizations.of(context).filterReset,
                      style: TextStyle(
                          color: AppGlass.of(context).sheetAccentInk(AppColors.error), fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // ── Scrollable content ────────────────────────────────────
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                children: [
                  _PrioritySection(
                    draft: _draft,
                    isDark: isDark,
                    onChange: (f) => setState(() => _draft = f),
                  ),
                  _divider(),
                  _DateRangeSection(
                    draft: _draft,
                    isDark: isDark,
                    onChange: (f) => setState(() => _draft = f),
                  ),
                  _divider(),
                  _SortSection(
                    draft: _draft,
                    isDark: isDark,
                    onChange: (f) => setState(() => _draft = f),
                  ),
                  _divider(),
                  Consumer<MyTaskProvider>(
                    builder: (_, provider, _) => _CategorySection(
                      draft: _draft,
                      isDark: isDark,
                      categories: provider.categories,
                      isLoading: provider.isLoadingCategories,
                      onChange: (f) => setState(() => _draft = f),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),

            // ── Apply button ──────────────────────────────────────────
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPad + 16),
              decoration: BoxDecoration(
                color: bgColor,
                border: Border(
                  top: BorderSide(
                    color: AppGlass.of(context).sep,
                  ),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _apply,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: Text(
                    AppLocalizations.of(context).filterApply,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Divider(
          height: 1,
          color: AppGlass.of(context).sep,
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Sections
// ─────────────────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String title;
  final bool isDark;

  const _SectionTitle({required this.title, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white70 : AppColors.textSecondary,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ── Priority ─────────────────────────────────────────────────────────────────
class _PrioritySection extends StatelessWidget {
  final TaskFilter draft;
  final bool isDark;
  final ValueChanged<TaskFilter> onChange;

  const _PrioritySection({
    required this.draft,
    required this.isDark,
    required this.onChange,
  });

  static const _priorities = ['low', 'medium', 'high'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: AppLocalizations.of(context).filterPriority, isDark: isDark),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _PriorityChip(
              label: AppLocalizations.of(context).filterAll,
              color: AppColors.primary,
              isActive: draft.priority == null,
              isDark: isDark,
              onTap: () => onChange(draft.copyWith(priority: null)),
              dotColor: false,
            ),
            ..._priorities.map((p) {
              final color = PriorityUtils.colorOf(p);
              return _PriorityChip(
                label: PriorityUtils.labelOf(p),
                color: color,
                isActive: draft.priority == p,
                isDark: isDark,
                onTap: () => onChange(draft.copyWith(priority: p)),
              );
            }),
          ],
        ),
      ],
    );
  }
}

class _PriorityChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;
  final bool dotColor;

  const _PriorityChip({
    required this.label,
    required this.color,
    required this.isActive,
    required this.isDark,
    required this.onTap,
    this.dotColor = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? color.withValues(alpha: isDark ? 0.22 : 0.12)
              : isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : AppColors.grey100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? color.withValues(alpha: 0.5)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isActive ? color : color.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight:
                    isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? AppGlass.of(context).chipInk(color) : AppGlass.of(context).ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _aglFilterDateFired = false;

// ── Date Range ───────────────────────────────────────────────────────────────
class _DateRangeSection extends StatelessWidget {
  final TaskFilter draft;
  final bool isDark;
  final ValueChanged<TaskFilter> onChange;

  const _DateRangeSection({
    required this.draft,
    required this.isDark,
    required this.onChange,
  });

  static DateFormat get _fmt => DateFormat('d MMM yyyy', DateFormatter.localeTag);
  static final _paramFmt = DateFormat('yyyy-MM-dd');

  Future<void> _pick(BuildContext context, bool isFrom) async {
    final now = DateTime.now();
    final fromDate =
        draft.from != null ? DateTime.tryParse(draft.from!) : null;
    final toDate = draft.to != null ? DateTime.tryParse(draft.to!) : null;

    final initial = isFrom ? (fromDate ?? now) : (toDate ?? now);
    final firstDate = isFrom ? DateTime(now.year - 2) : (fromDate ?? DateTime(now.year - 2));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 5),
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

    if (picked == null) return;
    final str = _paramFmt.format(picked);

    if (isFrom) {
      // Jika from > to, reset to
      final newTo =
          (toDate != null && picked.isAfter(toDate)) ? null : draft.to;
      onChange(draft.copyWith(from: str, to: newTo));
    } else {
      onChange(draft.copyWith(to: str));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fromDate =
        draft.from != null ? DateTime.tryParse(draft.from!) : null;
    final toDate = draft.to != null ? DateTime.tryParse(draft.to!) : null;
    final hasRange = fromDate != null || toDate != null;
    if (aglDebugEnv['AGLIFT_FILTER_DATE'] == 'range' && !_aglFilterDateFired) {
      _aglFilterDateFired = true;
      final now = DateTime.now();
      WidgetsBinding.instance.addPostFrameCallback((_) => onChange(draft.copyWith(
          from: _paramFmt.format(now.subtract(const Duration(days: 7))), to: _paramFmt.format(now))));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _SectionTitle(title: AppLocalizations.of(context).filterDeadlineRange, isDark: isDark),
            const Spacer(),
            if (hasRange)
              GestureDetector(
                onTap: () => onChange(draft.copyWith(from: null, to: null)),
                child: Text(
                  AppLocalizations.of(context).delete,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppGlass.of(context).sheetAccentInk(AppColors.error),
                      fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _DateTile(
                label: AppLocalizations.of(context).filterFrom,
                value: fromDate != null ? _fmt.format(fromDate) : null,
                isDark: isDark,
                onTap: () => _pick(context, true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Icon(Icons.arrow_forward_rounded,
                  size: 16, color: AppGlass.of(context).ink2),
            ),
            Expanded(
              child: _DateTile(
                label: AppLocalizations.of(context).filterTo,
                value: toDate != null ? _fmt.format(toDate) : null,
                isDark: isDark,
                onTap: () => _pick(context, false),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DateTile extends StatelessWidget {
  final String label;
  final String? value;
  final bool isDark;
  final VoidCallback onTap;

  const _DateTile({
    required this.label,
    required this.value,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: hasValue
              ? AppColors.primary.withValues(alpha: isDark ? 0.15 : 0.07)
              : isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : AppColors.grey100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasValue
                ? AppColors.primary.withValues(alpha: 0.35)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 14,
              color: hasValue ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: hasValue
                          ? AppGlass.of(context).chipInk(AppColors.primary)
                          : AppGlass.of(context).ink2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? AppLocalizations.of(context).filterPickDate,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          hasValue ? FontWeight.w600 : FontWeight.w400,
                      color: hasValue
                          ? (isDark ? Colors.white : AppColors.textPrimary)
                          : AppGlass.of(context).ink2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Sort ─────────────────────────────────────────────────────────────────────
class _SortSection extends StatelessWidget {
  final TaskFilter draft;
  final bool isDark;
  final ValueChanged<TaskFilter> onChange;

  const _SortSection({
    required this.draft,
    required this.isDark,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sortOptions = <(String, String)>[
      ('created_at', l10n.filterSortCreatedAt),
      ('due_date', l10n.filterSortDueDate),
      ('heading', l10n.filterSortTitle),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: l10n.filterSort, isDark: isDark),

        // Sort field
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: sortOptions.map((opt) {
            final (value, label) = opt;
            final isActive = draft.sort == value;
            return GestureDetector(
              onTap: () => onChange(value == 'heading' && draft.sort != 'heading'
                  ? draft.copyWith(sort: value, order: 'asc')
                  : draft.copyWith(sort: value)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.primary
                          .withValues(alpha: isDark ? 0.22 : 0.1)
                      : isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : AppColors.grey100,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isActive
                        ? AppColors.primary.withValues(alpha: 0.5)
                        : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive
                        ? AppGlass.of(context).chipInk(AppColors.primary)
                        : AppGlass.of(context).ink2,
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 12),

        // Order toggle
        Row(
          children: [
            _OrderBtn(
              label: taskSortOrderLabel(l10n, draft.sort, 'desc'),
              icon: Icons.arrow_downward_rounded,
              isActive: draft.order == 'desc',
              isDark: isDark,
              onTap: () => onChange(draft.copyWith(order: 'desc')),
            ),
            const SizedBox(width: 10),
            _OrderBtn(
              label: taskSortOrderLabel(l10n, draft.sort, 'asc'),
              icon: Icons.arrow_upward_rounded,
              isActive: draft.order == 'asc',
              isDark: isDark,
              onTap: () => onChange(draft.copyWith(order: 'asc')),
            ),
          ],
        ),
      ],
    );
  }
}

class _OrderBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  const _OrderBtn({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
                : isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : AppColors.grey100,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive
                  ? AppColors.primary.withValues(alpha: 0.5)
                  : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isActive ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive
                      ? AppGlass.of(context).chipInk(AppColors.primary)
                      : AppGlass.of(context).ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Category ─────────────────────────────────────────────────────────────────
class _CategorySection extends StatelessWidget {
  final TaskFilter draft;
  final bool isDark;
  final List<TaskCategoryModel> categories;
  final bool isLoading;
  final ValueChanged<TaskFilter> onChange;

  const _CategorySection({
    required this.draft,
    required this.isDark,
    required this.categories,
    required this.isLoading,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _SectionTitle(title: AppLocalizations.of(context).filterCategory, isDark: isDark),
            if (isLoading) ...[
              const SizedBox(width: 8),
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primary),
              ),
            ],
          ],
        ),
        if (categories.isEmpty && !isLoading)
          Text(
            AppLocalizations.of(context).editTaskCategoryNone,
            style: TextStyle(
                fontSize: 13, color: AppGlass.of(context).ink2),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GestureDetector(
                onTap: () => onChange(draft.copyWith(categoryId: null)),
                child: _CategoryChip(
                  label: AppLocalizations.of(context).filterAll,
                  isActive: draft.categoryId == null,
                  isDark: isDark,
                ),
              ),
              ...categories.map((cat) => GestureDetector(
                    onTap: () =>
                        onChange(draft.copyWith(categoryId: cat.id)),
                    child: _CategoryChip(
                      label: cat.name,
                      isActive: draft.categoryId == cat.id,
                      isDark: isDark,
                    ),
                  )),
            ],
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final bool isDark;

  const _CategoryChip({
    required this.label,
    required this.isActive,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isActive
            ? AppColors.teal.withValues(alpha: isDark ? 0.22 : 0.1)
            : isDark
                ? Colors.white.withValues(alpha: 0.04)
                : AppColors.grey100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive
              ? AppColors.teal.withValues(alpha: 0.5)
              : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          color: isActive
              ? AppGlass.of(context).chipInk(AppColors.teal)
              : AppGlass.of(context).ink2,
        ),
      ),
    );
  }
}