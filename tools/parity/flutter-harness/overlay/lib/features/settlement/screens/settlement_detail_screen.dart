import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/features/settlement/models/settlement_model.dart';
import 'package:sistem_aglift/features/settlement/providers/settlement_provider.dart';
import 'package:sistem_aglift/features/settlement/widgets/settlement_detail_form.dart';
import 'package:sistem_aglift/features/settlement/widgets/settlement_widgets.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/bill_attachment.dart';
import 'package:sistem_aglift/shared/widgets/custom_alert_dialog.dart';
import 'package:sistem_aglift/shared/widgets/custom_snackbar.dart';

class SettlementDetailScreen extends StatefulWidget {
  final int settlementId;

  const SettlementDetailScreen({super.key, required this.settlementId});

  @override
  State<SettlementDetailScreen> createState() => _SettlementDetailScreenState();
}

class _SettlementDetailScreenState extends State<SettlementDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SettlementProvider>().fetchDetail(widget.settlementId);
    });
    final debugNote = aglDebugEnv['AGLIFT_NOTE_DIALOG'] ?? '';
    if (debugNote.isNotEmpty) {
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        final provider = context.read<SettlementProvider>();
        if (debugNote == 'submit') {
          _submit(provider);
          return;
        }
        for (final action in provider.actions) {
          if (debugNote == 'reject' ? action.isReject : action.isApprove) {
            _runAction(provider, action);
            break;
          }
        }
      });
    }
  }

  void _toast(String? error, String success) {
    if (!mounted) return;
    CustomSnackbar.show(
      context,
      message: error ?? success,
      type: error == null ? SnackbarType.success : SnackbarType.error,
    );
  }

  Future<String?> _askNote({required String title, String? message, required String confirm, required Color color}) {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message != null) ...[
              Text(message, style: TextStyle(color: AppGlass.of(context).ink2)),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: ctrl,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.settlementNote,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, ctrl.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppGlass.labelOn(context, color)),
            child: Text(confirm),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  Future<void> _submit(SettlementProvider provider) async {
    final l10n = AppLocalizations.of(context);
    if (provider.details.isEmpty) {
      CustomSnackbar.show(context, message: l10n.settlementSubmitNeedsDetail, type: SnackbarType.warning);
      return;
    }
    final note = await _askNote(
      title: l10n.settlementSubmitTitle,
      message: l10n.settlementSubmitMessage,
      confirm: l10n.settlementSubmit,
      color: AppColors.primary,
    );
    if (note == null || !mounted) return;
    _toast(await provider.submit(widget.settlementId, note), l10n.settlementSubmitted);
  }

  Future<void> _delete(SettlementProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final ok = await CustomAlertDialog.show(
      context,
      title: l10n.delete,
      message: l10n.settlementDeleteConfirm,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      confirmColor: AppColors.error,
    );
    if (ok != true || !mounted) return;
    final error = await provider.delete(widget.settlementId);
    if (!mounted) return;
    _toast(error, l10n.settlementDeleted);
    if (error == null) Navigator.pop(context);
  }

  Future<void> _copy(SettlementProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final (copy, error) = await provider.copy(widget.settlementId);
    if (!mounted) return;
    _toast(error, l10n.settlementCopied);
    if (copy != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SettlementDetailScreen(settlementId: copy.id)),
      );
    }
  }

  Future<void> _runAction(SettlementProvider provider, SettlementAction action) async {
    final l10n = AppLocalizations.of(context);
    final note = await _askNote(
      title: _actionLabel(action, l10n),
      confirm: _actionLabel(action, l10n),
      color: _actionColor(action),
    );
    if (note == null || !mounted) return;
    _toast(await provider.runAction(widget.settlementId, action, note), l10n.settlementActionDone);
  }

  Future<void> _editDetail(SettlementProvider provider, [SettlementDetailModel? detail]) async {
    final l10n = AppLocalizations.of(context);
    final saved = await showSettlementDetailForm(context, settlementId: widget.settlementId, detail: detail);
    if (saved == null || !mounted) return;
    final warning = saved.billWarning;
    if (warning == null) {
      CustomSnackbar.show(context, message: l10n.settlementDetailSaved, type: SnackbarType.success);
    } else {
      CustomSnackbar.show(
        context,
        message: l10n.financeBillSavedWithWarning(warning),
        type: SnackbarType.warning,
        duration: const Duration(seconds: 5),
      );
    }
  }

  Future<void> _deleteDetail(SettlementProvider provider, SettlementDetailModel detail) async {
    final l10n = AppLocalizations.of(context);
    final ok = await CustomAlertDialog.show(
      context,
      title: l10n.delete,
      message: l10n.settlementDetailDeleteConfirm,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      confirmColor: AppColors.error,
    );
    if (ok != true || !mounted) return;
    _toast(await provider.deleteDetail(widget.settlementId, detail.id), l10n.settlementDetailDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;

    return Consumer<SettlementProvider>(
      builder: (context, provider, _) {
        final settlement = provider.current?.id == widget.settlementId ? provider.current : null;
        Widget body;
        if (settlement == null && provider.isLoadingDetail) {
          body = const Center(child: CircularProgressIndicator(color: AppColors.primary));
        } else if (settlement == null) {
          body = SettlementEmptyState(
            icon: Icons.cloud_off_rounded,
            title: provider.detailError ?? l10n.settlementDetailLoadFailed,
            action: TextButton.icon(
              onPressed: () => provider.fetchDetail(widget.settlementId),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.retry),
              style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).accentInk(AppColors.primary)),
            ),
          );
        } else {
          body = RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => provider.fetchDetail(widget.settlementId, silent: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                _SummaryCard(settlement: settlement, provider: provider),
                if (provider.advance != null) ...[
                  const SizedBox(height: 14),
                  _AdvanceCard(advance: provider.advance!),
                ],
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${l10n.settlementDetails} (${provider.details.length})',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
                      ),
                    ),
                    if (settlement.isDraft)
                      TextButton.icon(
                        onPressed: provider.isBusy ? null : () => _editDetail(provider),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(l10n.settlementAddDetail),
                        style: TextButton.styleFrom(
                          foregroundColor: AppGlass.of(context).accentInk(AppColors.primary),
                          minimumSize: const Size(44, 44),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (provider.details.isEmpty)
                  _NoDetails(isDraft: settlement.isDraft)
                else
                  for (final detail in provider.details) ...[
                    _DetailTile(
                      detail: detail,
                      category: provider.categoryName(detail.categoryId) ?? detail.categoryName,
                      editable: settlement.isDraft && !provider.isBusy,
                      onEdit: () => _editDetail(provider, detail),
                      onDelete: () => _deleteDetail(provider, detail),
                      onOpenBill: detail.billUrl == null ? null : () => openBillUrl(context, detail.billUrl!),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: const GlassBarBackground(),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              color: fg,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.pop(context),
            ),
            title: Text(
              settlement?.code ?? l10n.financeSettlement,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
          body: body,
          bottomNavigationBar: settlement == null ? null : _buildActionBar(provider, settlement, isDark),
        );
      },
    );
  }

  Widget? _buildActionBar(SettlementProvider provider, SettlementModel settlement, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final busy = provider.isBusy;
    List<Widget> buttons;
    if (settlement.isDraft) {
      buttons = [
        _BarButton(
          label: l10n.delete,
          icon: Icons.delete_outline_rounded,
          color: AppColors.error,
          outlined: true,
          onPressed: busy ? null : () => _delete(provider),
        ),
        _BarButton(
          label: l10n.settlementSubmit,
          icon: Icons.send_rounded,
          color: AppColors.primary,
          busy: busy,
          onPressed: busy ? null : () => _submit(provider),
          expand: 2,
        ),
      ];
    } else if (settlement.isRejected && !settlement.isCopied) {
      buttons = [
        _BarButton(
          label: l10n.settlementCopy,
          icon: Icons.copy_all_rounded,
          color: AppColors.primary,
          busy: busy,
          onPressed: busy ? null : () => _copy(provider),
        ),
      ];
    } else if (settlement.isInApproval && provider.actions.isNotEmpty) {
      final sorted = [...provider.actions]..sort((a, b) => (a.isReject ? 0 : 1) - (b.isReject ? 0 : 1));
      buttons = [
        for (final action in sorted)
          _BarButton(
            label: _actionLabel(action, l10n),
            icon: action.isReject ? Icons.close_rounded : Icons.check_rounded,
            color: _actionColor(action),
            outlined: action.isReject,
            busy: busy && !action.isReject,
            onPressed: busy ? null : () => _runAction(provider, action),
          ),
      ];
    } else if (settlement.isInApproval) {
      return SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF57C00).withValues(alpha: isDark ? 0.18 : 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 18, color: Color(0xFFF57C00)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.settlementAwaitingApproval,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFFF57C00)),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      return null;
    }

    // Kaca di luar, SafeArea di dalam: latar bilah sampai tepi bawah layar.
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      fill: AppGlass.of(context).sheet,
      blur: 24,
      elevated: false,
      borderRadius: BorderRadius.zero,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(flex: (buttons[i] as _BarButton).expand, child: buttons[i]),
            ],
          ],
        ),
      ),
    );
  }

  String _actionLabel(SettlementAction action, AppLocalizations l10n) {
    if (action.isApprove) return l10n.approvalApprove;
    if (action.isReject) return l10n.approvalReject;
    return action.name;
  }

  Color _actionColor(SettlementAction action) {
    if (action.isReject) return AppColors.error;
    if (action.isApprove) return AppGlass.of(context).solidFill(AppColors.success);
    return AppColors.primary;
  }
}

class _BarButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool outlined;
  final bool busy;
  final int expand;
  final VoidCallback? onPressed;

  const _BarButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.outlined = false,
    this.busy = false,
    this.expand = 1,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    final child = busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: outlined ? color : Colors.white),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
    return SizedBox(
      height: 48,
      child: outlined
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppGlass.of(context).textInk(color),
                side: BorderSide(color: color.withValues(alpha: 0.5)),
                shape: shape,
              ),
              child: child,
            )
          : FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: AppGlass.labelOn(context, color),
                disabledBackgroundColor: color.withValues(alpha: 0.55),
                disabledForegroundColor: Colors.white,
                shape: shape,
              ),
              child: child,
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final SettlementModel settlement;
  final SettlementProvider provider;

  const _SummaryCard({required this.settlement, required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actual = provider.details.isEmpty ? settlement.price : provider.detailsTotal;
    final advance = provider.advance?.price;
    final diff = advance == null ? null : advance - actual;
    final (diffLabel, diffColor) = switch (diff) {
      null => (null, Colors.white),
      final d when d > 0 => (l10n.settlementRefund, const Color(0xFFB9F6CA)),
      final d when d < 0 => (l10n.settlementShortfall, const Color(0xFFFFECB3)),
      _ => (l10n.settlementBalanced, Colors.white),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0270B3), kSettlementAccentDark],
        ),
        boxShadow: [
          BoxShadow(color: kSettlementAccent.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.settlementCreatedOn(settlementDate(settlement.createdAt)),
                  style: TextStyle(fontSize: 12.5, color: Colors.white),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  settlementStatusLabel(settlement.status, l10n),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.settlementActualAmount,
            style: TextStyle(fontSize: 12.5, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Text(
            settlementMoney(actual),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          if (advance != null) ...[
            const SizedBox(height: 14),
            Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
            const SizedBox(height: 12),
            _SummaryRow(label: l10n.settlementAdvanceAmount, value: settlementMoney(advance)),
            const SizedBox(height: 6),
            _SummaryRow(
              label: diffLabel!,
              value: settlementMoney(diff!.abs()),
              color: diffColor,
              bold: true,
            ),
          ],
          if (settlement.copyReff != null) ...[
            const SizedBox(height: 10),
            Text(
              l10n.settlementCopiedFrom,
              style: TextStyle(fontSize: 12, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool bold;

  const _SummaryRow({required this.label, required this.value, this.color = Colors.white, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 13.5, color: color)),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: color),
        ),
      ],
    );
  }
}

class _AdvanceCard extends StatelessWidget {
  final SettlementAdvance advance;

  const _AdvanceCard({required this.advance});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;
    final muted = isDark ? Colors.white54 : AppColors.textSecondary;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFF57C00).withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.payments_rounded, size: 21, color: Color(0xFFF57C00)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.settlementAdvance.toUpperCase(),
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: muted),
                ),
                const SizedBox(height: 3),
                Text(
                  advance.itemName.isEmpty ? advance.code : advance.itemName,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: fg),
                ),
                const SizedBox(height: 3),
                Text(
                  '${advance.code} · ${settlementDate(advance.purchaseDate)}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                if ((advance.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(advance.description!, style: TextStyle(fontSize: 12.5, height: 1.35, color: muted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoDetails extends StatelessWidget {
  final bool isDraft;

  const _NoDetails({required this.isDraft});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          Icon(Icons.receipt_long_rounded, size: 28, color: kSettlementAccent.withValues(alpha: 0.8)),
          const SizedBox(height: 8),
          Text(
            l10n.settlementNoDetails,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          if (isDraft) ...[
            const SizedBox(height: 4),
            Text(
              l10n.settlementNoDetailsHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white54 : AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  final SettlementDetailModel detail;
  final String? category;
  final bool editable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onOpenBill;

  const _DetailTile({
    required this.detail,
    required this.category,
    required this.editable,
    required this.onEdit,
    required this.onDelete,
    this.onOpenBill,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;
    final muted = isDark ? Colors.white54 : AppColors.textSecondary;
    final subtitle = [
      if ((category ?? '').isNotEmpty) category!,
      settlementDate(detail.estdate),
    ].join(' · ');
    final glass = AppGlass.of(context);
    final l10n = AppLocalizations.of(context);
    final actionCount = (onOpenBill != null ? 1 : 0) + (editable ? 1 : 0);
    final hasActions = actionCount > 0;
    // Dua baris: judul + nominal, lalu kategori · tanggal + tombol. Tombol 48pt menempel di sudut
    // kanan bawah ubin (di dalam Stack) supaya area sentuhnya memakai padding ubin, bukan menambah tinggi.
    return GlassSurface(
      borderRadius: BorderRadius.circular(14),
      onTap: editable ? onEdit : onOpenBill,
      padding: hasActions ? const EdgeInsets.fromLTRB(14, 12, 0, 0) : const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(right: hasActions ? 14 : 0, bottom: hasActions ? 14 : 0),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: kSettlementAccent.withValues(alpha: isDark ? 0.2 : 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.receipt_long_rounded, size: 18, color: glass.accentInk(kSettlementAccent)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              detail.remarks,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            settlementMoney(detail.amount),
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg),
                          ),
                        ],
                      ),
                      SizedBox(height: hasActions ? 6 : 3),
                      Padding(
                        padding: EdgeInsets.only(right: hasActions ? actionCount * 48.0 - 14 : 0),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (hasActions)
            Positioned(
              right: 0,
              bottom: 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onOpenBill != null)
                    IconButton(
                      onPressed: onOpenBill,
                      tooltip: l10n.financeBillOpen,
                      icon: const Icon(Icons.attach_file_rounded, size: 20),
                      color: glass.accentInk(AppColors.primary),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    ),
                  if (editable)
                    IconButton(
                      onPressed: onDelete,
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      color: glass.accentInk(AppColors.error),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
