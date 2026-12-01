import 'package:sistem_aglift/debug_env.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/features/finance_request/models/finance_request_model.dart';
import 'package:sistem_aglift/features/finance_request/providers/finance_request_provider.dart';
import 'package:sistem_aglift/features/finance_request/screens/finance_request_form_screen.dart';
import 'package:sistem_aglift/features/finance_request/widgets/finance_request_detail_form.dart';
import 'package:sistem_aglift/features/finance_request/widgets/finance_request_widgets.dart';
import 'package:sistem_aglift/features/settlement/models/settlement_model.dart';
import 'package:sistem_aglift/features/settlement/widgets/settlement_widgets.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/bill_attachment.dart';
import 'package:sistem_aglift/shared/widgets/custom_alert_dialog.dart';
import 'package:sistem_aglift/shared/widgets/custom_snackbar.dart';

class FinanceRequestDetailScreen extends StatefulWidget {
  final int requestId;

  const FinanceRequestDetailScreen({super.key, required this.requestId});

  @override
  State<FinanceRequestDetailScreen> createState() => _FinanceRequestDetailScreenState();
}

class _FinanceRequestDetailScreenState extends State<FinanceRequestDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FinanceRequestProvider>().fetchDetail(widget.requestId);
    });
    final debugNote = aglDebugEnv['AGLIFT_NOTE_DIALOG'] ?? '';
    if (debugNote.isNotEmpty) {
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        final provider = context.read<FinanceRequestProvider>();
        final item = provider.current;
        if (debugNote == 'submit') {
          if (item != null) _submit(provider, item);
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

  Future<void> _edit(FinanceRequestProvider provider, FinanceRequestModel item) async {
    final saved = await Navigator.push<FinanceRequestFormResult>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<FinanceRequestProvider>.value(
          value: provider,
          child: FinanceRequestFormScreen(existing: item),
        ),
      ),
    );
    if (saved == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final warning = saved.billWarning;
    if (warning == null) {
      _toast(null, l10n.financeRequestSaved);
    } else {
      CustomSnackbar.show(
        context,
        message: l10n.financeBillSavedWithWarning(warning),
        type: SnackbarType.warning,
        duration: const Duration(seconds: 5),
      );
    }
    provider.fetchDetail(widget.requestId, silent: true);
  }

  Future<void> _submit(FinanceRequestProvider provider, FinanceRequestModel item) async {
    final l10n = AppLocalizations.of(context);
    if (item.isDetail && item.details.isEmpty) {
      CustomSnackbar.show(context, message: l10n.settlementSubmitNeedsDetail, type: SnackbarType.warning);
      return;
    }
    final note = await _askNote(
      title: l10n.financeRequestSubmitTitle(provider.kind.title(l10n)),
      message: l10n.settlementSubmitMessage,
      confirm: l10n.settlementSubmit,
      color: AppColors.primary,
    );
    if (note == null || !mounted) return;
    _toast(await provider.submit(widget.requestId, note), l10n.financeRequestSubmitted);
  }

  Future<void> _delete(FinanceRequestProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final ok = await CustomAlertDialog.show(
      context,
      title: l10n.delete,
      message: l10n.financeRequestDeleteConfirm,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      confirmColor: AppColors.error,
    );
    if (ok != true || !mounted) return;
    final error = await provider.delete(widget.requestId);
    if (!mounted) return;
    _toast(error, l10n.financeRequestDeleted);
    if (error == null) Navigator.pop(context);
  }

  Future<void> _copy(FinanceRequestProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final (copy, error) = await provider.copy(widget.requestId);
    if (!mounted) return;
    _toast(error, l10n.settlementCopied);
    if (copy != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider<FinanceRequestProvider>.value(
            value: provider,
            child: FinanceRequestDetailScreen(requestId: copy.id),
          ),
        ),
      );
    }
  }

  Future<void> _runAction(FinanceRequestProvider provider, SettlementAction action) async {
    final l10n = AppLocalizations.of(context);
    final note = await _askNote(
      title: _actionLabel(action, l10n),
      confirm: _actionLabel(action, l10n),
      color: _actionColor(action),
    );
    if (note == null || !mounted) return;
    _toast(await provider.runAction(widget.requestId, action, note), l10n.settlementActionDone);
  }

  Future<void> _editDetail([SettlementDetailModel? detail]) async {
    final l10n = AppLocalizations.of(context);
    final saved = await showFinanceRequestDetailForm(context, headerId: widget.requestId, detail: detail);
    if (saved == true && mounted) {
      CustomSnackbar.show(context, message: l10n.settlementDetailSaved, type: SnackbarType.success);
    }
  }

  Future<void> _deleteDetail(FinanceRequestProvider provider, SettlementDetailModel detail) async {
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
    _toast(await provider.deleteDetail(widget.requestId, detail.id), l10n.settlementDetailDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;

    return Consumer<FinanceRequestProvider>(
      builder: (context, provider, _) {
        final kind = provider.kind;
        final item = provider.current?.id == widget.requestId ? provider.current : null;
        Widget body;
        if (item == null && provider.isLoadingDetail) {
          body = const Center(child: CircularProgressIndicator(color: AppColors.primary));
        } else if (item == null) {
          body = SettlementEmptyState(
            icon: Icons.cloud_off_rounded,
            color: kind.accent,
            title: provider.detailError ?? l10n.financeRequestDetailLoadFailed,
            action: TextButton.icon(
              onPressed: () => provider.fetchDetail(widget.requestId),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.retry),
              style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).accentInk(AppColors.primary)),
            ),
          );
        } else {
          body = RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => provider.fetchDetail(widget.requestId, silent: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                _SummaryCard(item: item, provider: provider),
                const SizedBox(height: 14),
                _InfoCard(item: item),
                if (item.billUrl != null) ...[
                  const SizedBox(height: 14),
                  BillAttachmentTile(url: item.billUrl!, accent: AppColors.primary),
                ],
                if (item.isDetail) ...[
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l10n.settlementDetails} (${item.details.length})',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
                        ),
                      ),
                      if (item.isDraft)
                        TextButton.icon(
                          onPressed: provider.isBusy ? null : () => _editDetail(),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: Text(l10n.settlementAddDetail),
                          style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).accentInk(AppColors.primary), minimumSize: const Size(44, 44)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (item.details.isEmpty)
                    _NoDetails(isDraft: item.isDraft, accent: kind.accent)
                  else
                    for (final detail in item.details) ...[
                      _DetailTile(
                        detail: detail,
                        accent: kind.accent,
                        symbol: item.currencySymbol,
                        category: provider.detailCategoryName(detail.categoryId) ?? detail.categoryName,
                        editable: item.isDraft && !provider.isBusy,
                        onEdit: () => _editDetail(detail),
                        onDelete: () => _deleteDetail(provider, detail),
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
                if (item.timeline.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text(
                    l10n.financeRequestApprovals,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
                  ),
                  const SizedBox(height: 8),
                  _ApprovalTimeline(steps: item.timeline),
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
              item?.code ?? kind.title(l10n),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg),
            ),
            actions: [
              if (item != null && item.isDraft)
                IconButton(
                  icon: Icon(Icons.edit_rounded, color: isDark ? Colors.white70 : AppColors.textSecondary),
                  tooltip: l10n.financeRequestEditDraft,
                  onPressed: provider.isBusy ? null : () => _edit(provider, item),
                ),
            ],
          ),
          body: body,
          bottomNavigationBar: item == null ? null : _buildActionBar(provider, item, isDark),
        );
      },
    );
  }

  Widget? _buildActionBar(FinanceRequestProvider provider, FinanceRequestModel item, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final busy = provider.isBusy;
    const accent = AppColors.primary;
    List<_BarButton> buttons;
    if (item.isDraft) {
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
          color: accent,
          busy: busy,
          onPressed: busy ? null : () => _submit(provider, item),
          expand: 2,
        ),
      ];
    } else if (item.isRejected && !item.isCopied) {
      buttons = [
        _BarButton(
          label: l10n.settlementCopy,
          icon: Icons.copy_all_rounded,
          color: accent,
          busy: busy,
          onPressed: busy ? null : () => _copy(provider),
        ),
      ];
    } else if (item.isInApproval && provider.actions.isNotEmpty) {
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
    } else if (item.isInApproval) {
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
              Expanded(flex: buttons[i].expand, child: buttons[i]),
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
  final FinanceRequestModel item;
  final FinanceRequestProvider provider;

  const _SummaryCard({required this.item, required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kind = item.kind;
    final amount = item.isDetail && item.details.isNotEmpty ? provider.detailsTotal : item.price;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          // Digelapkan sampai tulisan putih >= 4,5:1 (oranye Advance dulu 2,4-2,9:1);
          // magenta dan hijau sudah cukup tua, jadi tidak berubah.
          colors: [
            AppGlass.onLightGlass(kind.accent, maxLuminance: 0.18),
            AppGlass.onLightGlass(kind.accentDark, maxLuminance: 0.18),
          ],
        ),
        boxShadow: [
          BoxShadow(color: kind.accent.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.settlementCreatedOn(settlementDate(item.createdAt)),
                  style: TextStyle(fontSize: 12.5, color: Colors.white),
                ),
              ),
              if (item.isUrgent) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    l10n.financeRequestUrgencyUrgent,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  settlementStatusLabel(item.status, l10n),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            financeMoney(amount, symbol: item.currencySymbol),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          if (item.copyReff != null) ...[
            const SizedBox(height: 10),
            Text(
              l10n.financeRequestCopiedFrom,
              style: TextStyle(fontSize: 12, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final FinanceRequestModel item;

  const _InfoCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rows = <(IconData, String, String)>[
      if ((item.categoryName ?? '').isNotEmpty) (Icons.category_rounded, l10n.settlementDetailCategory, item.categoryName!),
      (Icons.event_rounded, l10n.financeRequestPurchaseDate, settlementDate(item.purchaseDate)),
      if ((item.purchaseFrom ?? '').isNotEmpty) (Icons.storefront_rounded, l10n.financeRequestPurchaseFromLabel, item.purchaseFrom!),
      if (item.clientId != null)
        (Icons.business_rounded, l10n.financeRequestClient, item.clientName ?? '#${item.clientId}'),
      if (item.projectId != null)
        (Icons.folder_special_rounded, l10n.project, item.projectName ?? '#${item.projectId}'),
      (
        Icons.account_balance_wallet_rounded,
        l10n.financeRequestPaymentType,
        item.isTransfer ? l10n.financeRequestPaymentTransfer : l10n.financeRequestPaymentCash,
      ),
      if (item.isTransfer && (item.payee ?? '').isNotEmpty) (Icons.person_outline_rounded, l10n.financeRequestPayee, item.payee!),
      if (item.isTransfer && ((item.bankName ?? '').isNotEmpty || (item.bankAccount ?? '').isNotEmpty))
        (
          Icons.account_balance_rounded,
          l10n.financeRequestBankName,
          [item.bankName, item.bankAccount].where((v) => (v ?? '').isNotEmpty).join(' · '),
        ),
      if ((item.requesterName ?? '').isNotEmpty) (Icons.badge_outlined, l10n.financeRequestRequester, item.requesterName!),
      if ((item.description ?? '').isNotEmpty) (Icons.notes_rounded, l10n.financeRequestNotesLabel, item.description!),
    ];

    return GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppGlass.of(context).sep),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(rows[i].$1, size: 18, color: AppGlass.of(context).accentInk(item.kind.accent)),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 120,
                    child: Text(
                      rows[i].$2,
                      style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white54 : AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rows[i].$3,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ApprovalTimeline extends StatelessWidget {
  final List<FinanceApprovalStep> steps;

  const _ApprovalTimeline({required this.steps});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sorted = [...steps]..sort((a, b) => a.stateId.compareTo(b.stateId));
    return GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppGlass.of(context).sep),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    sorted[i].isApproved
                        ? Icons.check_circle_rounded
                        : sorted[i].isRejected
                            ? Icons.cancel_rounded
                            : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: sorted[i].isApproved
                        ? AppColors.success
                        : sorted[i].isRejected
                            ? AppColors.error
                            : (isDark ? Colors.white38 : AppColors.textDisabled),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sorted[i].userName ?? '—',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if ((sorted[i].stateName ?? '').isNotEmpty) sorted[i].stateName!,
                            sorted[i].isApproved
                                ? settlementStatusLabel('approved', l10n)
                                : sorted[i].isRejected
                                    ? settlementStatusLabel('rejected', l10n)
                                    : l10n.financeRequestApprovalPending,
                            if (sorted[i].approvalDate != null) settlementDate(sorted[i].approvalDate),
                          ].join(' · '),
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : AppColors.textSecondary),
                        ),
                        if ((sorted[i].remarks ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            sorted[i].remarks!,
                            style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : AppColors.textPrimary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoDetails extends StatelessWidget {
  final bool isDraft;
  final Color accent;

  const _NoDetails({required this.isDraft, required this.accent});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          Icon(Icons.receipt_long_rounded, size: 28, color: accent.withValues(alpha: 0.8)),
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
              l10n.financeRequestAmountFromDetails,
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
  final Color accent;
  final String? symbol;
  final String? category;
  final bool editable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DetailTile({
    required this.detail,
    required this.accent,
    required this.symbol,
    required this.category,
    required this.editable,
    required this.onEdit,
    required this.onDelete,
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
    // Susunan dua baris yang sama dengan ubin rincian Settlement (tombol 48pt di sudut kanan bawah).
    return GlassSurface(
      borderRadius: BorderRadius.circular(14),
      onTap: editable ? onEdit : null,
      padding: editable ? const EdgeInsets.fromLTRB(14, 12, 0, 0) : const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(right: editable ? 14 : 0, bottom: editable ? 14 : 0),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isDark ? 0.2 : 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.receipt_long_rounded, size: 18, color: AppGlass.of(context).accentInk(accent)),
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
                            financeMoney(detail.amount, symbol: symbol),
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg),
                          ),
                        ],
                      ),
                      SizedBox(height: editable ? 6 : 3),
                      Padding(
                        padding: EdgeInsets.only(right: editable ? 48.0 - 14 : 0),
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
          if (editable)
            Positioned(
              right: 0,
              bottom: 0,
              child: IconButton(
                onPressed: onDelete,
                tooltip: AppLocalizations.of(context).delete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppGlass.of(context).accentInk(AppColors.error),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              ),
            ),
        ],
      ),
    );
  }
}
