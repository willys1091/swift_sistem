import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/utils/bill_upload.dart';
import 'package:sistem_aglift/debug_env.dart';
import 'package:sistem_aglift/features/finance_request/models/finance_request_model.dart';
import 'package:sistem_aglift/features/finance_request/providers/finance_request_provider.dart';
import 'package:sistem_aglift/features/finance_request/widgets/finance_request_widgets.dart';
import 'package:sistem_aglift/features/settlement/widgets/settlement_widgets.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/bill_attachment.dart';

/// Hasil form saat tersimpan: dokumen + peringatan bukti (null bila bukti
/// aman atau tidak diubah). Pemanggil menampilkan peringatan itu sebagai
/// pengganti toast sukses biasa.
typedef FinanceRequestFormResult = ({FinanceRequestModel model, String? billWarning});

class _ThousandsFormatter extends TextInputFormatter {
  static final _format = NumberFormat('#,###', 'id_ID');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final trimmed = digits.length > 15 ? digits.substring(0, 15) : digits;
    final text = _format.format(int.parse(trimmed));
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class FinanceRequestFormScreen extends StatefulWidget {
  final FinanceRequestModel? existing;

  const FinanceRequestFormScreen({super.key, this.existing});

  @override
  State<FinanceRequestFormScreen> createState() => _FinanceRequestFormScreenState();
}

class _FinanceRequestFormScreenState extends State<FinanceRequestFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _itemCtrl;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _payeeCtrl;
  late final TextEditingController _bankCtrl;
  late final TextEditingController _accountCtrl;
  late final TextEditingController _notesCtrl;

  int? _categoryId;
  int? _currencyId;
  FinanceOption? _client;
  FinanceOption? _project;
  DateTime? _date;
  String _urgency = 'normal';
  String _paymentType = 'cash';
  BillUpload? _bill;
  bool _removeBill = false;
  bool _autovalidate = false;
  bool _loadingOptions = false;
  String? _optionsError;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _itemCtrl = TextEditingController(text: e?.itemName ?? '');
    _fromCtrl = TextEditingController(text: e?.purchaseFrom ?? '');
    _amountCtrl = TextEditingController(
      text: e == null || e.isDetail || e.price <= 0 ? '' : NumberFormat('#,###', 'id_ID').format(e.price.round()),
    );
    _payeeCtrl = TextEditingController(text: e?.payee ?? '');
    _bankCtrl = TextEditingController(text: e?.bankName ?? '');
    _accountCtrl = TextEditingController(text: e?.bankAccount ?? '');
    _notesCtrl = TextEditingController(text: e?.description ?? '');
    _categoryId = e?.categoryId;
    _currencyId = e?.currencyId;
    if (e?.clientId != null) _client = FinanceOption(id: e!.clientId!, name: e.clientName ?? '#${e.clientId}');
    if (e?.projectId != null) _project = FinanceOption(id: e!.projectId!, name: e.projectName ?? '#${e.projectId}');
    final now = DateTime.now();
    _date = e?.purchaseDate ?? DateTime(now.year, now.month, now.day);
    _urgency = e?.urgency ?? 'normal';
    _paymentType = e?.paymentType ?? 'cash';
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOptions());
    if (aglDebugEnv['AGLIFT_FORM_DATE'] == '1') {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) _pickDate();
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_itemCtrl, _fromCtrl, _amountCtrl, _payeeCtrl, _bankCtrl, _accountCtrl, _notesCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loadingOptions = true;
      _optionsError = null;
    });
    final provider = context.read<FinanceRequestProvider>();
    final error = await provider.fetchOptions(force: true);
    if (!mounted) return;
    final options = provider.options;
    setState(() {
      _loadingOptions = false;
      _optionsError = error;
      if (options != null && _currencyId == null) {
        _currencyId = options.defaultCurrencyId ?? (options.currencies.isEmpty ? null : options.currencies.first.id);
      }
    });
  }

  double? get _amount => double.tryParse(_amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''));

  /// Bukti wajib untuk Reimbursement / Petty Cash: saat membuat, dan saat
  /// mengubah draft yang belum punya bukti (lihat FinanceRequestModel.billMissing).
  bool _billRequired(FinanceRequestKind kind) => widget.existing?.billMissing ?? kind.billRequired;

  bool _billMissing(FinanceRequestKind kind) => _billRequired(kind) && _bill == null;

  bool _isDetailCategory(FinanceFormOptions? options) {
    final category = options?.category(_categoryId);
    if (category != null) return category.isDetail;
    return widget.existing?.isDetail ?? false;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickClient(FinanceFormOptions options) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showFinanceOptionPicker(
      context,
      title: l10n.financeRequestClient,
      options: options.clients,
      accent: AppColors.primary,
      selectedId: _client?.id,
    );
    if (picked != null && picked.id != 0 && mounted) setState(() => _client = picked);
  }

  Future<void> _pickProject(FinanceFormOptions options) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showFinanceOptionPicker(
      context,
      title: l10n.financeRequestProject,
      options: options.projects,
      accent: AppColors.primary,
      selectedId: _project?.id,
      noneLabel: l10n.financeRequestNoProject,
    );
    if (picked == null || !mounted) return;
    setState(() => _project = picked.id == 0 ? null : picked);
  }

  Future<void> _save() async {
    final provider = context.read<FinanceRequestProvider>();
    final options = provider.options;
    setState(() => _autovalidate = true);
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid || _date == null || _client == null || _billMissing(provider.kind)) {
      setState(() {});
      return;
    }
    final isDetail = _isDetailCategory(options);
    final transfer = _paymentType == 'transfer';
    final body = <String, dynamic>{
      'item_name': _itemCtrl.text.trim(),
      'category_id': _categoryId,
      'purchase_date': DateFormat('yyyy-MM-dd').format(_date!),
      'purchase_from': _fromCtrl.text.trim().isEmpty ? null : _fromCtrl.text.trim(),
      if (!isDetail) 'price': _amount!.toInt(),
      'currency_id': _currencyId,
      'client_id': _client!.id,
      'project_id': _project?.id,
      if (provider.kind.hasUrgency) 'urgency': _urgency,
      'payment_type': _paymentType,
      'description': _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      'payee': transfer ? _payeeCtrl.text.trim() : null,
      'bank_name': transfer ? _bankCtrl.text.trim() : null,
      'bank_account': transfer ? _accountCtrl.text.trim() : null,
    };
    setState(() => _error = null);
    final (model, error, billWarning) = await provider.save(
      body,
      id: widget.existing?.id,
      bill: _bill,
      removeBill: _removeBill && _bill == null,
    );
    if (!mounted) return;
    if (model != null) {
      Navigator.pop<FinanceRequestFormResult>(context, (model: model, billWarning: billWarning));
      return;
    }
    setState(() => _error = error);
  }

  InputDecoration _decoration(String label, Color accent, {String? hint, Widget? prefix}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefix,
      filled: true,
      fillColor: isDark ? Colors.white.withValues(alpha: 0.04) : AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppGlass.of(context).sep),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: isDark ? AppColors.primaryLight : accent, width: 1.6),
      ),
    );
  }

  Widget _segmented<T>({
    required String label,
    required List<(T, String)> items,
    required T value,
    required ValueChanged<T> onChanged,
    required Color accent,
    required bool enabled,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: isDark ? Colors.white60 : AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  selected: items[i].$1 == value,
                  button: true,
                  child: GestureDetector(
                    onTap: enabled ? () => onChanged(items[i].$1) : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: items[i].$1 == value
                            ? accent
                            : (isDark ? Colors.white.withValues(alpha: 0.04) : AppColors.surface),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: items[i].$1 == value
                              ? accent
                              : (AppGlass.of(context).sep),
                        ),
                      ),
                      child: Text(
                        items[i].$2,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: items[i].$1 == value ? Colors.white : (isDark ? Colors.white70 : AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _pickerField({
    required String label,
    required String? value,
    required IconData icon,
    required Color accent,
    required VoidCallback? onTap,
    String? errorText,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: InputDecorator(
        decoration: _decoration(label, accent, prefix: Icon(icon, size: 20)).copyWith(
          errorText: errorText,
          suffixIcon: const Icon(Icons.expand_more_rounded),
        ),
        isEmpty: value == null,
        child: value == null
            ? null
            : Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, color: isDark ? Colors.white : AppColors.textPrimary),
              ),
      ),
    );
  }

  Widget _billField(FinanceRequestKind kind, AppLocalizations l10n, bool busy) {
    final existing = widget.existing;
    final currentName = _removeBill ? null : existing?.bill;
    return BillAttachmentField(
      label: _billRequired(kind) || existing?.bill != null ? l10n.financeBill : l10n.financeBillOptional,
      accent: AppColors.primary,
      picked: _bill,
      currentName: currentName,
      currentUrl: _removeBill ? null : existing?.billUrl,
      canRemoveCurrent: kind.billRemovable,
      removedNotice: _removeBill,
      enabled: !busy,
      errorText: _autovalidate && _billMissing(kind) ? l10n.financeBillRequired : null,
      onPicked: (file) => setState(() => _bill = file),
      onRemove: () => setState(() {
        if (_bill != null) {
          _bill = null;
        } else if (kind.billRemovable) {
          _removeBill = true;
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;
    final provider = context.watch<FinanceRequestProvider>();
    final kind = provider.kind;
    const accent = AppColors.primary;
    final options = provider.options;
    final busy = provider.isBusy;
    final isDetail = _isDetailCategory(options);
    final transfer = _paymentType == 'transfer';
    final title = widget.existing == null ? l10n.financeRequestNew(kind.title(l10n)) : l10n.financeRequestEdit(kind.title(l10n));

    Widget body;
    if (options == null && _loadingOptions) {
      body = const Center(child: CircularProgressIndicator(color: accent));
    } else if (options == null) {
      body = SettlementEmptyState(
        icon: Icons.cloud_off_rounded,
        color: kind.accent,
        title: _optionsError ?? l10n.financeRequestOptionsFailed,
        action: TextButton.icon(
          onPressed: _loadOptions,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(l10n.retry),
          style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).accentInk(accent)),
        ),
      );
    } else {
      final categoryValid = options.categories.any((c) => c.id == _categoryId);
      final currencyValid = options.currencies.any((c) => c.id == _currencyId);
      body = Form(
        key: _formKey,
        autovalidateMode: _autovalidate ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextFormField(
              controller: _itemCtrl,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: _decoration(l10n.financeRequestItemName, accent, prefix: const Icon(Icons.short_text_rounded, size: 20)),
              validator: (v) => (v ?? '').trim().isEmpty ? l10n.financeRequestItemNameRequired : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: categoryValid ? _categoryId : null,
              isExpanded: true,
              decoration: _decoration(l10n.settlementDetailCategory, accent, prefix: const Icon(Icons.category_rounded, size: 20)),
              items: [
                for (final c in options.categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: busy ? null : (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? l10n.settlementDetailCategoryRequired : null,
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: busy ? null : _pickDate,
              child: InputDecorator(
                decoration: _decoration(l10n.financeRequestPurchaseDate, accent, prefix: const Icon(Icons.event_rounded, size: 20))
                    .copyWith(errorText: _autovalidate && _date == null ? l10n.settlementDetailDateRequired : null),
                child: Text(_date == null ? '' : settlementDate(_date), style: TextStyle(fontSize: 15, color: fg)),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _fromCtrl,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: _decoration(l10n.financeRequestPurchaseFrom, accent, prefix: const Icon(Icons.storefront_rounded, size: 20)),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: DropdownButtonFormField<int>(
                    initialValue: currencyValid ? _currencyId : null,
                    isExpanded: true,
                    decoration: _decoration(l10n.financeRequestCurrency, accent),
                    items: [
                      for (final c in options.currencies)
                        DropdownMenuItem(value: c.id, child: Text(c.code.isEmpty ? c.symbol : c.code)),
                    ],
                    onChanged: busy ? null : (v) => setState(() => _currencyId = v),
                    validator: (v) => v == null ? l10n.financeRequestCurrency : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: isDetail
                      ? InputDecorator(
                          decoration: _decoration(l10n.financeRequestAmount, accent),
                          child: Text(
                            l10n.financeRequestAmountFromDetails,
                            style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : AppColors.textSecondary),
                          ),
                        )
                      : TextFormField(
                          controller: _amountCtrl,
                          enabled: !busy,
                          keyboardType: TextInputType.number,
                          inputFormatters: [_ThousandsFormatter()],
                          decoration: _decoration(l10n.financeRequestAmount, accent),
                          validator: (_) => (_amount ?? 0) <= 0 ? l10n.settlementDetailAmountRequired : null,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _billField(kind, l10n, busy),
            const SizedBox(height: 14),
            _pickerField(
              label: l10n.financeRequestClient,
              value: _client?.name,
              icon: Icons.business_rounded,
              accent: accent,
              onTap: busy ? null : () => _pickClient(options),
              errorText: _autovalidate && _client == null ? l10n.financeRequestClientRequired : null,
            ),
            const SizedBox(height: 14),
            _pickerField(
              label: l10n.financeRequestProject,
              value: _project?.name ?? l10n.financeRequestNoProject,
              icon: Icons.folder_special_rounded,
              accent: accent,
              onTap: busy ? null : () => _pickProject(options),
            ),
            if (kind.hasUrgency) ...[
              const SizedBox(height: 16),
              _segmented<String>(
                label: l10n.financeRequestUrgency,
                items: [
                  ('normal', l10n.financeRequestUrgencyNormal),
                  ('urgent', l10n.financeRequestUrgencyUrgent),
                ],
                value: _urgency,
                onChanged: (v) => setState(() => _urgency = v),
                accent: accent,
                enabled: !busy,
              ),
            ],
            const SizedBox(height: 16),
            _segmented<String>(
              label: l10n.financeRequestPaymentType,
              items: [
                ('cash', l10n.financeRequestPaymentCash),
                ('transfer', l10n.financeRequestPaymentTransfer),
              ],
              value: _paymentType,
              onChanged: (v) => setState(() => _paymentType = v),
              accent: accent,
              enabled: !busy,
            ),
            if (transfer) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _payeeCtrl,
                enabled: !busy,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: _decoration(l10n.financeRequestPayee, accent, prefix: const Icon(Icons.person_outline_rounded, size: 20)),
                validator: (v) => transfer && (v ?? '').trim().isEmpty ? l10n.financeRequestTransferRequired : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _bankCtrl,
                enabled: !busy,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                decoration: _decoration(l10n.financeRequestBankName, accent, prefix: const Icon(Icons.account_balance_rounded, size: 20)),
                validator: (v) => transfer && (v ?? '').trim().isEmpty ? l10n.financeRequestTransferRequired : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _accountCtrl,
                enabled: !busy,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(30)],
                decoration: _decoration(l10n.financeRequestBankAccount, accent, prefix: const Icon(Icons.numbers_rounded, size: 20)),
                validator: (v) => transfer && (v ?? '').trim().isEmpty ? l10n.financeRequestTransferRequired : null,
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesCtrl,
              enabled: !busy,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: _decoration(l10n.financeRequestDescription, accent),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_error!, style: const TextStyle(fontSize: 13, color: AppColors.error)),
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Selama simpan (bisa unggah bukti s.d. 10 MB) layar tidak boleh ditutup
    // lewat X / back / swipe iOS: request tetap jalan, hasil + peringatan
    // bukti hilang dan pengguna bisa membuat dokumen dua kali.
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          flexibleSpace: const GlassBarBackground(),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, size: 22),
            color: fg,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: busy ? null : () => Navigator.pop(context),
          ),
          title: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg)),
        ),
        body: body,
        bottomNavigationBar: options == null
            ? null
            // Kaca di luar, SafeArea di dalam: latar bilah sampai tepi bawah layar.
            : GlassSurface(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                fill: AppGlass.of(context).sheet,
                blur: 24,
                elevated: false,
                borderRadius: BorderRadius.zero,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: busy ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: AppGlass.labelOn(context, accent),
                        disabledBackgroundColor: accent.withValues(alpha: 0.6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                            )
                          : Text(l10n.save, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
