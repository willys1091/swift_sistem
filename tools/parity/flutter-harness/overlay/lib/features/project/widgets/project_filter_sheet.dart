import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/debug_env.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/project/providers/project_provider.dart';
import 'package:sistem_aglift/features/project/widgets/project_widgets.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';

/// Open the project filter/sort sheet.
Future<void> showProjectFilterSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<ProjectProvider>(),
      child: const _ProjectFilterSheet(),
    ),
  );
}

class _ProjectFilterSheet extends StatefulWidget {
  const _ProjectFilterSheet();

  @override
  State<_ProjectFilterSheet> createState() => _ProjectFilterSheetState();
}

class _ProjectFilterSheetState extends State<_ProjectFilterSheet> {
  late ProjectFilter _draft;

  @override
  void initState() {
    super.initState();
    _draft = context.read<ProjectProvider>().filter;
  }

  void _apply() {
    context.read<ProjectProvider>().applyFilter(_draft);
    Navigator.pop(context);
  }

  void _reset() {
    // Preserve the free-text search (it lives in the app-bar field).
    setState(() => _draft = ProjectFilter(search: _draft.search));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppGlass.of(context).fill;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final l10n = AppLocalizations.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => GlassSurface(
        fill: AppGlass.of(context).sheet,
        blur: 30,
        elevated: false,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        child: Column(
          children: [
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
              child: Row(
                children: [
                  Text(
                    l10n.filterTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (_draft.activeCount > 0)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        l10n.filterActiveCount(_draft.activeCount),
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
                      l10n.filterReset,
                      style: TextStyle(
                          color: AppGlass.of(context).sheetAccentInk(AppColors.error), fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                children: [
                  _StatusSection(
                    draft: _draft,
                    isDark: isDark,
                    onChange: (f) => setState(() => _draft = f),
                  ),
                  _divider(isDark),
                  _DateRangeSection(
                    draft: _draft,
                    isDark: isDark,
                    onChange: (f) => setState(() => _draft = f),
                  ),
                  _divider(isDark),
                  _SortSection(
                    draft: _draft,
                    isDark: isDark,
                    onChange: (f) => setState(() => _draft = f),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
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
                    l10n.filterApply,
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

  Widget _divider(bool isDark) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Divider(
          height: 1,
          color: AppGlass.of(context).sep,
        ),
      );
}

// ── Shared section title ──────────────────────────────────────────────────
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

// ── Status ────────────────────────────────────────────────────────────────
class _StatusSection extends StatelessWidget {
  final ProjectFilter draft;
  final bool isDark;
  final ValueChanged<ProjectFilter> onChange;

  const _StatusSection({
    required this.draft,
    required this.isDark,
    required this.onChange,
  });

  static const _statuses = [
    'not started',
    'in progress',
    'on hold',
    'completed',
    'cancelled',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: l10n.filterStatus, isDark: isDark),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterChip(
              label: l10n.filterAll,
              color: AppColors.primary,
              isActive: draft.status == null,
              isDark: isDark,
              dot: false,
              onTap: () => onChange(draft.copyWith(status: null)),
            ),
            ..._statuses.map((s) => _FilterChip(
                  label: projectStatusLabel(s, l10n),
                  color: projectStatusColor(s),
                  isActive: draft.status == s,
                  isDark: isDark,
                  onTap: () => onChange(draft.copyWith(status: s)),
                )),
          ],
        ),
      ],
    );
  }
}

/// Generic pill chip (colored dot optional) — matches MyTask filter styling.
class _FilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool isActive;
  final bool isDark;
  final bool dot;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.color,
    required this.isActive,
    required this.isDark,
    required this.onTap,
    this.dot = true,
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
            color: isActive ? color.withValues(alpha: 0.5) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot) ...[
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
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? AppGlass.of(context).chipInk(color) : AppGlass.of(context).ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Date range (created_at) ─────────────────────────────────────────────────
bool _aglFilterDateFired = false;

class _DateRangeSection extends StatelessWidget {
  final ProjectFilter draft;
  final bool isDark;
  final ValueChanged<ProjectFilter> onChange;

  const _DateRangeSection({
    required this.draft,
    required this.isDark,
    required this.onChange,
  });

  static DateFormat get _fmt => DateFormat('d MMM yyyy', DateFormatter.localeTag);
  static final _paramFmt = DateFormat('yyyy-MM-dd');

  Future<void> _pick(BuildContext context, bool isFrom) async {
    final now = DateTime.now();
    final fromDate = draft.from != null ? DateTime.tryParse(draft.from!) : null;
    final toDate = draft.to != null ? DateTime.tryParse(draft.to!) : null;

    final initial = isFrom ? (fromDate ?? now) : (toDate ?? now);
    final firstDate =
        isFrom ? DateTime(now.year - 3) : (fromDate ?? DateTime(now.year - 3));

    final lastDate = DateTime(now.year + 1);
    final clamped = initial.isBefore(firstDate)
        ? firstDate
        : (initial.isAfter(lastDate) ? lastDate : initial);

    final picked = await showDatePicker(
      context: context,
      initialDate: clamped,
      firstDate: firstDate,
      lastDate: lastDate,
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
      final newTo = (toDate != null && picked.isAfter(toDate)) ? null : draft.to;
      onChange(draft.copyWith(from: str, to: newTo));
    } else {
      onChange(draft.copyWith(to: str));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fromDate = draft.from != null ? DateTime.tryParse(draft.from!) : null;
    final toDate = draft.to != null ? DateTime.tryParse(draft.to!) : null;
    final hasRange = fromDate != null || toDate != null;
    if (aglDebugEnv['AGLIFT_FILTER_DATE'] == '1' && !_aglFilterDateFired) {
      _aglFilterDateFired = true;
      Future.delayed(const Duration(seconds: 3), () {
        if (context.mounted) _pick(context, true);
      });
    }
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
            _SectionTitle(title: l10n.filterCreatedRange, isDark: isDark),
            const Spacer(),
            if (hasRange)
              TextButton(
                onPressed: () => onChange(draft.copyWith(from: null, to: null)),
                style: TextButton.styleFrom(
                  foregroundColor: AppGlass.of(context).sheetAccentInk(AppColors.error),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n.delete,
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
                label: l10n.filterFrom,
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
                label: l10n.filterTo,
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
            Icon(Icons.calendar_today_rounded,
                size: 14,
                color: hasValue ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2),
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
                      color:
                          hasValue ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? AppLocalizations.of(context).filterPickDate,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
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

// ── Sort ─────────────────────────────────────────────────────────────────
class _SortSection extends StatelessWidget {
  final ProjectFilter draft;
  final bool isDark;
  final ValueChanged<ProjectFilter> onChange;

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
      ('project_name', l10n.filterSortProjectName),
      ('status', l10n.filterSortStatus),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: l10n.filterSort, isDark: isDark),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: sortOptions.map((opt) {
            final (value, label) = opt;
            final isActive = draft.sort == value;
            return GestureDetector(
              onTap: () => onChange(draft.copyWith(sort: value)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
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
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color:
                        isActive ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _OrderBtn(
              label: l10n.filterSortNewest,
              icon: Icons.arrow_downward_rounded,
              isActive: draft.order == 'desc',
              isDark: isDark,
              onTap: () => onChange(draft.copyWith(order: 'desc')),
            ),
            const SizedBox(width: 10),
            _OrderBtn(
              label: l10n.filterSortOldest,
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
              Icon(icon,
                  size: 14,
                  color: isActive ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color:
                      isActive ? AppGlass.of(context).chipInk(AppColors.primary) : AppGlass.of(context).ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
