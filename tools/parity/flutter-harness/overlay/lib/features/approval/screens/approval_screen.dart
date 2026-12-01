import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/approval/models/approval_model.dart';
import 'package:sistem_aglift/features/approval/providers/approval_provider.dart';
import 'package:sistem_aglift/features/finance_request/models/finance_request_model.dart';
import 'package:sistem_aglift/features/finance_request/widgets/finance_request_widgets.dart';
import 'package:sistem_aglift/features/settlement/screens/settlement_detail_screen.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/centered_refresh_indicator.dart';
import 'package:sistem_aglift/shared/widgets/custom_snackbar.dart' show CustomSnackbar, SnackbarType;
import 'package:sistem_aglift/shared/widgets/segmented_tab_bar.dart';

bool canOpenApprovalDocument(ApprovalModel item) =>
    item.documentId != null &&
    (item.module == 'settlement' || FinanceRequestKindX.fromModule(item.module) != null);

void openApprovalDocument(BuildContext context, ApprovalModel item) {
  final id = item.documentId;
  if (id == null) return;
  final kind = FinanceRequestKindX.fromModule(item.module);
  final Future<void> opened;
  if (item.module == 'settlement') {
    opened = Navigator.push(context, MaterialPageRoute(builder: (_) => SettlementDetailScreen(settlementId: id)));
  } else if (kind != null) {
    opened = openFinanceRequestDetail(context, kind, id);
  } else {
    return;
  }
  opened.then((_) {
    if (context.mounted) context.read<ApprovalProvider>().fetchApprovals();
  });
}

class ApprovalScreen extends StatefulWidget {
  const ApprovalScreen({super.key});

  @override
  State<ApprovalScreen> createState() => _ApprovalScreenState();
}

class _ApprovalScreenState extends State<ApprovalScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final debugTab = int.tryParse(aglDebugEnv['AGLIFT_APPROVAL_TAB'] ?? '');
    if (debugTab != null) {
      Future.delayed(const Duration(milliseconds: 1500), () { if (mounted) _tabController.animateTo(debugTab); });
    }
    if (aglDebugEnv['AGLIFT_APPROVAL_REJECT'] == '1') {
      Future.delayed(const Duration(milliseconds: 2000), () { if (mounted) _showRejectDialog(); });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ApprovalProvider>().fetchApprovals();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // ── Header ──────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Padding(
                // 16 = margin jalur tab; judul dan subjudul tetap di 20 (16 + 4).
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  l10n.approvalTitle,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  l10n.approvalSubtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppGlass.of(context).ink2,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Tab bar segmented; 40 + 8.5 = tinggi baris tab sebelumnya.
              SegmentedTabBar(
                controller: _tabController,
                padding: const EdgeInsets.only(bottom: 8.5),
                tabs: [
                  Consumer<ApprovalProvider>(
                    builder: (_, p, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.approvalPending),
                        if (p.pendingCount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${p.pendingCount}',
                              style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text(l10n.approvalHistory),
                ],
              ),
            ],
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1),

        // ── Body ─────────────────────────────────────────────────────────
        Expanded(
          child: Consumer<ApprovalProvider>(
            builder: (context, provider, _) {
              if (provider.isLoading) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              if (provider.errorMessage != null && provider.approvals.isEmpty) {
                return _ErrorState(
                  message: provider.errorStatusCode == 404
                      ? l10n.approvalUnavailable
                      : l10n.approvalLoadFailed,
                  onRetry: provider.fetchApprovals,
                );
              }

              return TabBarView(
                controller: _tabController,
                children: [
                  // Tab Menunggu
                  _ApprovalList(
                    items: provider.pendingApprovals,
                    emptyMessage: l10n.approvalNoPending,
                    emptyIcon: Icons.check_circle_outline_rounded,
                    showActions: true,
                    onApprove: (id) => _handleApprove(id, provider),
                    onReject: (id) => _handleReject(id, provider),
                  ),
                  // Tab Riwayat
                  _ApprovalList(
                    items: provider.approvals
                        .where((a) => !a.isPending)
                        .toList(),
                    emptyMessage: l10n.approvalNoHistory,
                    emptyIcon: Icons.history_rounded,
                    showActions: false,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _handleApprove(int id, ApprovalProvider provider) async {
    final ok = await provider.approve(id);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (ok) {
      CustomSnackbar.show(context,
          message: l10n.approvalApproved, type: SnackbarType.success);
    } else {
      CustomSnackbar.show(context,
          message: l10n.approvalApproveFailed, type: SnackbarType.error);
    }
  }

  Future<void> _handleReject(int id, ApprovalProvider provider) async {
    final reason = await _showRejectDialog();
    if (reason == null || !mounted) return;

    final ok = await provider.reject(id, reason: reason.isEmpty ? null : reason);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (ok) {
      CustomSnackbar.show(context,
          message: l10n.approvalRejected, type: SnackbarType.success);
    } else {
      CustomSnackbar.show(context,
          message: l10n.approvalRejectFailed, type: SnackbarType.error);
    }
  }

  Future<String?> _showRejectDialog() async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.approvalRejectTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.approvalRejectReasonLabel,
                style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: l10n.approvalRejectReasonHint,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppGlass.labelOn(context, AppColors.error),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(l10n.approvalReject),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// List widget
// ─────────────────────────────────────────────────────────────────────────────
class _ApprovalList extends StatelessWidget {
  final List<ApprovalModel> items;
  final String emptyMessage;
  final IconData emptyIcon;
  final bool showActions;
  final void Function(int id)? onApprove;
  final void Function(int id)? onReject;

  const _ApprovalList({
    required this.items,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.showActions,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(emptyIcon, size: 56, color: AppColors.textDisabled),
            const SizedBox(height: 12),
            Text(emptyMessage,
                style: TextStyle(color: AppGlass.of(context).ink2)),
          ],
        ),
      );
    }

    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final hPad = isTablet ? 24.0 : 16.0;

    return CenteredRefreshIndicator(
      onRefresh: () => context.read<ApprovalProvider>().fetchApprovals(),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, MediaQuery.of(context).padding.bottom + 80),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (ctx, i) => _ApprovalCard(
          item: items[i],
          showActions: showActions,
          onApprove: onApprove,
          onReject: onReject,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Card widget
// ─────────────────────────────────────────────────────────────────────────────
class _ApprovalCard extends StatelessWidget {
  final ApprovalModel item;
  final bool showActions;
  final void Function(int)? onApprove;
  final void Function(int)? onReject;

  const _ApprovalCard({
    required this.item,
    required this.showActions,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final openable = canOpenApprovalDocument(item);

    return GlassSurface(
      borderRadius: BorderRadius.circular(14),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: openable ? () => openApprovalDocument(context, item) : null,
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Baris atas: modul badge + waktu ─────────────────────
            Row(
              children: [
                ApprovalModuleBadge(module: item.module, label: item.moduleLabel),
                const Spacer(),
                Text(
                  DateFormatter.relativeTime(item.requestedAt),
                  style: TextStyle(
                      fontSize: 11, color: AppGlass.of(context).ink2),
                ),
                if (!item.isPending) ...[
                  const SizedBox(width: 8),
                  _StatusBadge(status: item.status),
                ],
              ],
            ),
            const SizedBox(height: 10),

            // ── Judul ────────────────────────────────────────────────
            Text(
              item.title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),

            // ── Deskripsi ────────────────────────────────────────────
            if (item.description != null && item.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                item.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13, color: AppGlass.of(context).ink2),
              ),
            ],
            const SizedBox(height: 10),

            // ── Pemohon ──────────────────────────────────────────────
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                  // Inisial selalu dipasang; foto menutupinya bila berhasil dimuat
                  // (dulu lingkaran kosong bila fotonya gagal dimuat).
                  foregroundImage: item.requestedByAvatar != null
                      ? NetworkImage(item.requestedByAvatar!)
                      : null,
                  onForegroundImageError:
                      item.requestedByAvatar != null ? (_, _) {} : null,
                  child: Text(
                    item.requestedByName.isNotEmpty
                        ? item.requestedByName[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color:
                            AppGlass.of(context).chipInk(AppColors.primary)),
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  item.requestedByName,
                  style: TextStyle(
                      fontSize: 12, color: AppGlass.of(context).ink2),
                ),
              ],
            ),

            // ── Tombol aksi (hanya di tab Menunggu) ─────────────────
            if (showActions) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => onReject?.call(item.id),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppGlass.of(context).textInk(AppColors.error),
                        side: BorderSide(
                            color: AppColors.error.withValues(alpha: 0.5)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: Text(AppLocalizations.of(context).approvalReject,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => onApprove?.call(item.id),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppGlass.of(context).solidFill(AppColors.success),
                        foregroundColor: AppGlass.labelOn(context, AppColors.success),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: Text(AppLocalizations.of(context).approvalApprove,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      ),
      ),
    );
  }
}

// ── Module badge ──────────────────────────────────────────────────────────────
class ApprovalModuleBadge extends StatelessWidget {
  final String module;
  final String label;

  const ApprovalModuleBadge({super.key, required this.module, required this.label});

  static Color colorOf(String module) => switch (module) {
        'expense' => const Color(0xFFF57C00),
        'settlement' => const Color(0xFF0288D1),
        'reimbursement' => const Color(0xFFC2185B),
        'pettycash' => const Color(0xFF2E7D32),
        'task' => const Color(0xFF26C6DA),
        'project' => const Color(0xFF1D82F5),
        'finance' => const Color(0xFF66BB6A),
        'ticket' => const Color(0xFFFF7043),
        _ => AppColors.primary,
      };

  static IconData iconOf(String module) => switch (module) {
        'expense' => Icons.payments_rounded,
        'settlement' => Icons.fact_check_rounded,
        'reimbursement' => Icons.receipt_long_rounded,
        'pettycash' => Icons.savings_rounded,
        'task' => Icons.task_alt_rounded,
        'project' => Icons.folder_rounded,
        'finance' => Icons.account_balance_wallet_rounded,
        'ticket' => Icons.confirmation_number_rounded,
        _ => Icons.description_rounded,
      };

  Color get _color => colorOf(module);

  IconData get _icon => iconOf(module);

  String _label(AppLocalizations l10n) => switch (module) {
        'expense' => l10n.financeAdvance,
        'settlement' => l10n.financeSettlement,
        'reimbursement' => l10n.financeReimbursement,
        'pettycash' => l10n.financePettyCash,
        'task' => l10n.dashboardTask,
        'project' => l10n.project,
        'finance' => l10n.finance,
        'ticket' => l10n.ticket,
        _ => label.isNotEmpty ? label : l10n.approvalModuleGeneral,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 12, color: AppGlass.of(context).chipInk(_color)),
          const SizedBox(width: 4),
          Text(_label(AppLocalizations.of(context)),
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: AppGlass.of(context).chipInk(_color))),
        ],
      ),
    );
  }
}

// ── Status badge ──────────────────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  final ApprovalStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isApproved = status == ApprovalStatus.approved;
    final color = isApproved ? AppColors.success : AppColors.error;
    final label = isApproved ? l10n.approvalApprovedLabel : l10n.approvalRejectedLabel;
    final icon = isApproved ? Icons.check_circle_rounded : Icons.cancel_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppGlass.of(context).chipInk(color)),
          const SizedBox(width: 3),
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppGlass.of(context).chipInk(color))),
        ],
      ),
    );
  }
}

// ── Error state ───────────────────────────────────────────────────────────────
class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 52, color: AppColors.textDisabled),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppGlass.of(context).ink2),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(AppLocalizations.of(context).retry),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppGlass.labelOn(context, AppColors.primary),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
