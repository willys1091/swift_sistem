import SwiftUI

private func financeFormDigits(_ text: String) -> String {
    String(text.filter { $0.isASCII && $0.isNumber })
}

private func financeThousands(_ text: String) -> String {
    let digits = String(financeFormDigits(text).prefix(15))
    guard !digits.isEmpty, let value = Int(digits) else { return "" }
    return CurrencyFormatter.toNumber(value)
}

struct FinanceRequestFormResult {
    let model: FinanceRequestModel
    let billWarning: String?
}

struct FinanceRequestFormScreen: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    let existing: FinanceRequestModel?

    @State private var itemName: String
    @State private var purchaseFrom: String
    @State private var amountText: String
    @State private var payee: String
    @State private var bankName: String
    @State private var bankAccount: String
    @State private var notes: String

    @State private var categoryId: Int?
    @State private var currencyId: Int?
    @State private var client: FinanceOption?
    @State private var project: FinanceOption?
    @State private var date: DateTime?
    @State private var urgency: String
    @State private var paymentType: String
    @State private var bill: BillUpload?
    @State private var removeBill = false
    @State private var autovalidate = false
    @State private var loadingOptions = false
    @State private var optionsError: String?
    @State private var error: String?

    @State private var didInit = false
    @State private var categoryFrame: CGRect = .zero
    @State private var currencyFrame: CGRect = .zero
    @State private var keyboardHeight: CGFloat = 0
    @State private var barHeight: CGFloat = 73
    @FocusState private var bankFocused: Bool
    @FocusState private var accountFocused: Bool

    init(existing: FinanceRequestModel? = nil) {
        self.existing = existing
        let e = existing
        _itemName = State(initialValue: e?.itemName ?? "")
        _purchaseFrom = State(initialValue: e?.purchaseFrom ?? "")
        _amountText = State(initialValue: e.map { $0.isDetail || $0.price <= 0 ? "" : CurrencyFormatter.toNumber(Int($0.price.rounded())) } ?? "")
        _payee = State(initialValue: e?.payee ?? "")
        _bankName = State(initialValue: e?.bankName ?? "")
        _bankAccount = State(initialValue: e?.bankAccount ?? "")
        _notes = State(initialValue: e?.description ?? "")
        _categoryId = State(initialValue: e?.categoryId)
        _currencyId = State(initialValue: e?.currencyId)
        var initialClient: FinanceOption?
        if let e, let clientId = e.clientId { initialClient = FinanceOption(id: clientId, name: e.clientName ?? "#\(clientId)") }
        _client = State(initialValue: initialClient)
        var initialProject: FinanceOption?
        if let e, let projectId = e.projectId { initialProject = FinanceOption(id: projectId, name: e.projectName ?? "#\(projectId)") }
        _project = State(initialValue: initialProject)
        let now = DateTime.now()
        _date = State(initialValue: e?.purchaseDate ?? DateTime(now.year, now.month, now.day))
        _urgency = State(initialValue: e?.urgency ?? "normal")
        _paymentType = State(initialValue: e?.paymentType ?? "cash")
    }

    private func loadOptions() async {
        loadingOptions = true
        optionsError = nil
        let mounted = AppRouter.shared.mountedCheck()
        let error = await provider.fetchOptions(force: true)
        guard mounted() else { return }
        let options = provider.options
        loadingOptions = false
        optionsError = error
        if let options, currencyId == nil {
            currencyId = options.defaultCurrencyId ?? options.currencies.first?.id
        }
    }

    private var amount: Double? {
        Double(financeFormDigits(amountText))
    }

    private func billRequired(_ kind: FinanceRequestKind) -> Bool {
        existing?.billMissing ?? kind.billRequired
    }

    private func billMissing(_ kind: FinanceRequestKind) -> Bool {
        billRequired(kind) && bill == nil
    }

    private func isDetailCategory(_ options: FinanceFormOptions?) -> Bool {
        if let category = options?.category(categoryId) { return category.isDetail }
        return existing?.isDetail ?? false
    }

    private var itemValidation: String? {
        itemName.trimmed.isEmpty ? L10n.financeRequestItemNameRequired : nil
    }

    private func categoryValidation(_ options: FinanceFormOptions) -> String? {
        options.categories.contains { $0.id == categoryId } ? nil : L10n.settlementDetailCategoryRequired
    }

    private func currencyValidation(_ options: FinanceFormOptions) -> String? {
        options.currencies.contains { $0.id == currencyId } ? nil : L10n.financeRequestCurrency
    }

    private var amountValidation: String? {
        (amount ?? 0) <= 0 ? L10n.settlementDetailAmountRequired : nil
    }

    private func transferValidation(_ value: String) -> String? {
        paymentType == "transfer" && value.trimmed.isEmpty ? L10n.financeRequestTransferRequired : nil
    }

    private func formErrors(_ options: FinanceFormOptions) -> [String] {
        var errors: [String?] = [itemValidation, categoryValidation(options), currencyValidation(options)]
        if !isDetailCategory(options) { errors.append(amountValidation) }
        if paymentType == "transfer" {
            errors.append(transferValidation(payee))
            errors.append(transferValidation(bankName))
            errors.append(transferValidation(bankAccount))
        }
        return errors.compactMap { $0 }
    }

    private func currencyLabel(_ options: FinanceFormOptions) -> String? {
        for c in options.currencies where c.id == currencyId {
            return c.code.isEmpty ? c.symbol : c.code
        }
        return nil
    }

    private func pickDate() async {
        let now = DateTime.now()
        let mounted = AppRouter.shared.mountedCheck()
        let picked = await subTaskShowDatePicker(
            initialDate: date ?? now,
            firstDate: DateTime(now.year - 5),
            lastDate: DateTime(now.year + 1, 12, 31)
        )
        if let picked, mounted() { date = picked }
    }

    private func pickClient(_ options: FinanceFormOptions) async {
        let mounted = AppRouter.shared.mountedCheck()
        let picked = await showFinanceOptionPicker(
            title: L10n.financeRequestClient,
            options: options.clients,
            accent: AppColors.primary,
            selectedId: client?.id
        )
        if let picked, picked.id != 0, mounted() { client = picked }
    }

    private func pickProject(_ options: FinanceFormOptions) async {
        let mounted = AppRouter.shared.mountedCheck()
        let picked = await showFinanceOptionPicker(
            title: L10n.financeRequestProject,
            options: options.projects,
            accent: AppColors.primary,
            selectedId: project?.id,
            noneLabel: L10n.financeRequestNoProject
        )
        guard let picked, mounted() else { return }
        project = picked.id == 0 ? nil : picked
    }

    private func pickCategory(_ options: FinanceFormOptions) async {
        guard !options.categories.isEmpty else { return }
        let picked = await PopupMenu.show(
            anchor: categoryFrame,
            items: options.categories.map { category in
                PopupMenuItemData(value: category.id) {
                    // Butir menu = gaya nilai terpilih (titleMedium 16), seperti DropdownButtonFormField Flutter.
                    Text(category.name).style(TextStyle.titleMedium.copyWith(fontFamily: .w400)).lineLimit(1)
                }
            },
            minWidth: categoryFrame.width,
            maxWidth: categoryFrame.width
        )
        if let picked { categoryId = picked }
    }

    private func pickCurrency(_ options: FinanceFormOptions) async {
        guard !options.currencies.isEmpty else { return }
        let picked = await PopupMenu.show(
            anchor: currencyFrame,
            items: options.currencies.map { currency in
                PopupMenuItemData(value: currency.id) {
                    Text(currency.code.isEmpty ? currency.symbol : currency.code).style(TextStyle.titleMedium.copyWith(fontFamily: .w400))
                }
            },
            minWidth: currencyFrame.width,
            maxWidth: currencyFrame.width
        )
        if let picked { currencyId = picked }
    }

    private func save() async {
        let options = provider.options
        autovalidate = true
        let errors = options.map { formErrors($0) } ?? []
        let valid = options != nil && errors.isEmpty
        if let first = errors.first {
            Task {
                try? await Task.sleep(for: .seconds(1))
                AccessibilityNotification.Announcement(first).post()
            }
        }
        guard valid, let date, let client, !billMissing(provider.kind) else { return }
        let isDetail = isDetailCategory(options)
        let transfer = paymentType == "transfer"
        let from = purchaseFrom.trimmed
        let description = notes.trimmed
        var body: [String: Any?] = [
            "item_name": itemName.trimmed,
            "category_id": categoryId,
            "purchase_date": DateFormat("yyyy-MM-dd").format(date),
            "purchase_from": from.isEmpty ? nil : from,
            "currency_id": currencyId,
            "client_id": client.id,
            "project_id": project?.id,
            "payment_type": paymentType,
            "description": description.isEmpty ? nil : description,
            "payee": transfer ? payee.trimmed : nil,
            "bank_name": transfer ? bankName.trimmed : nil,
            "bank_account": transfer ? bankAccount.trimmed : nil,
        ]
        if !isDetail { body["price"] = Int(amount ?? 0) }
        if provider.kind.hasUrgency { body["urgency"] = urgency }
        error = nil
        let mounted = AppRouter.shared.mountedCheck()
        let (model, failure, billWarning) = await provider.save(
            body,
            id: existing?.id,
            bill: bill,
            removeBill: removeBill && bill == nil
        )
        guard mounted() else { return }
        if let model {
            AppRouter.shared.pop(FinanceRequestFormResult(model: model, billWarning: billWarning))
            return
        }
        error = failure
        if let failure { AccessibilityNotification.Announcement(failure).post() }
    }

    private func decoration(_ label: String, accent: Color, hint: String? = nil, prefix: AnyView? = nil, error: String? = nil) -> InputDecoration {
        let isDark = colorScheme == .dark
        return InputDecoration(
            hintText: hint,
            labelText: label,
            prefixIcon: prefix,
            filled: true,
            fillColor: isDark ? Color.white.withValues(alpha: 0.04) : AppColors.surface,
            border: .outline(radius: 12, color: .clear, width: 0),
            enabledBorder: .outline(radius: 12, color: AppGlass.of(colorScheme).sep, width: 1),
            focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : accent, width: 1.6),
            focusedErrorBorder: .outline(radius: 12, color: .clear, width: 0),
            errorText: error
        )
    }

    private func billField(_ kind: FinanceRequestKind, busy: Bool) -> some View {
        let current = removeBill ? nil : existing?.bill
        return BillAttachmentField(
            label: billRequired(kind) || existing?.bill != nil ? L10n.financeBill : L10n.financeBillOptional,
            accent: AppColors.primary,
            picked: bill,
            currentName: current,
            currentUrl: removeBill ? nil : existing?.billUrl,
            canRemoveCurrent: kind.billRemovable,
            removedNotice: removeBill,
            enabled: !busy,
            errorText: autovalidate && billMissing(kind) ? L10n.financeBillRequired : nil,
            onPicked: { bill = $0 },
            onRemove: {
                if bill != nil {
                    bill = nil
                } else if kind.billRemovable {
                    removeBill = true
                }
            }
        )
    }

    private func segmented<T: Equatable>(
        label: String,
        items: [(T, String)],
        value: T,
        onChanged: @escaping (T) -> Void,
        accent: Color,
        enabled: Bool,
        isDark: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: isDark ? Colors.white60 : AppColors.textSecondary))
            Spacer().frame(height: 6)
            HStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    if index > 0 { Spacer().frame(width: 8) }
                    let selected = item.0 == value
                    Text(item.1)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w700,
                            color: selected ? Colors.white : (isDark ? Colors.white70 : AppColors.textSecondary)
                        ))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selected ? accent : (isDark ? Color.white.withValues(alpha: 0.04) : AppColors.surface))
                                .animation(.linear(duration: 0.16), value: selected)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(selected ? accent : (AppGlass.of(colorScheme).sep), lineWidth: 1)
                                .animation(.linear(duration: 0.16), value: selected)
                        )
                        .contentShape(Rectangle())
                        .pressable(haptic: .selection, enabled: enabled) { onChanged(item.0) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
                        .accessibilityAction { if enabled { onChanged(item.0) } }
                }
            }
        }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let kind = provider.kind
        let accent = AppColors.primary
        let options = provider.options
        let busy = provider.isBusy
        let isDetail = isDetailCategory(options)
        let transfer = paymentType == "transfer"
        let title = existing == nil ? L10n.financeRequestNew(kind.title) : L10n.financeRequestEdit(kind.title)
        let safeBottom = Presenter.windowSafeAreaInsets().bottom
        let barBottom = max(0, safeBottom - keyboardHeight)
        let bodyInset = max(0, max(keyboardHeight, barHeight + barBottom) - max(safeBottom, keyboardHeight))
        let close: (() -> Void)? = busy ? nil : { AppRouter.shared.pop() }

        ZStack(alignment: .bottom) {
            Scaffold(
                backgroundColor: Colors.transparent,
                appBar: {
                    MaterialAppBar(
                        backgroundColor: Colors.transparent,
                        flexibleSpace: AnyView(GlassBarBackground()),
                        title: {
                            Text(title).style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: fg))
                        },
                        leading: {
                            IconButtonView(icon: Icons.close_rounded, size: 22, color: fg, tooltip: L10n.close, onPressed: close)
                        }
                    )
                },
                body: {
                    if let options {
                        form(options, isDark: isDark, accent: accent, busy: busy, isDetail: isDetail, transfer: transfer)
                            .padding(.bottom, bodyInset)
                    } else if loadingOptions {
                        CircularProgressIndicator(color: accent)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .ignoresSafeArea(.container, edges: .bottom)
                    } else {
                        SettlementEmptyState(
                            icon: Icons.cloud_off_rounded,
                            title: optionsError ?? L10n.financeRequestOptionsFailed,
                            color: kind.accent
                        ) {
                            TextButtonView(
                                foregroundColor: AppGlass.of(colorScheme).accentInk(accent),
                                padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 16),
                                onPressed: { Task { await loadOptions() } }
                            ) {
                                HStack(spacing: 0) {
                                    Icon(Icons.refresh_rounded, size: 18)
                                    Spacer().frame(width: 8)
                                    Text(L10n.retry).style(nil)
                                }
                            }
                        }
                        .ignoresSafeArea(.container, edges: .bottom)
                    }
                }
            )
            if options != nil {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    bottomBar(isDark: isDark, accent: accent, busy: busy)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                        .padding(.bottom, barBottom)
                        // Kaca di luar, area aman di dalam: latar bilah sampai tepi bawah layar.
                        .background(
                            GlassSurface(borderRadius: .zero, fill: AppGlass.of(colorScheme).sheet, blur: 24, elevated: false) {
                                Color.clear
                            }
                        )
                }
                .ignoresSafeArea(.all, edges: .bottom)
            }
        }
        .modifier(FinanceFormPopBlocker(blocked: busy))
        .task {
            if didInit { return }
            didInit = true
            await loadOptions()
        }
        #if DEBUG
        .onAppear {
            if DebugLaunch.consume("AGLIFT_FORM_DATE") != nil {
                DebugLaunch.after(3.0) { Task { await pickDate() } }
            }
        }
        #endif
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            updateKeyboard(note)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { note in
            updateKeyboard(note, hidden: true)
        }
    }

    private func updateKeyboard(_ note: Notification, hidden: Bool = false) {
        let info = note.userInfo ?? [:]
        let end = (info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
        let height = hidden ? 0 : max(0, UIScreen.main.bounds.height - end.minY)
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        if duration > 0 {
            withAnimation(.timingCurve(0.17, 0.59, 0.4, 0.77, duration: duration)) { keyboardHeight = height }
        } else {
            keyboardHeight = height
        }
    }

    @ViewBuilder
    private func form(_ options: FinanceFormOptions, isDark: Bool, accent: Color, busy: Bool, isDetail: Bool, transfer: Bool) -> some View {
        let categoryValid = options.categories.contains { $0.id == categoryId }
        let previousAccount = bankAccount
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                InputField(
                    text: $itemName,
                    decoration: decoration(
                        L10n.financeRequestItemName,
                        accent: accent,
                        prefix: AnyView(Icon(Icons.short_text_rounded, size: 20)),
                        error: autovalidate ? itemValidation : nil
                    ),
                    textInputAction: .next,
                    textCapitalization: .sentences,
                    enabled: !busy
                )
                Spacer().frame(height: 14)
                FinanceFormPickerField(
                    label: L10n.settlementDetailCategory,
                    value: categoryValid ? options.category(categoryId)?.name : nil,
                    icon: Icons.category_rounded,
                    trailing: Icons.arrow_drop_down_rounded,
                    error: autovalidate ? categoryValidation(options) : nil,
                    onTap: busy ? nil : { Task { await pickCategory(options) } }
                )
                .readGlobalFrame($categoryFrame)
                Spacer().frame(height: 14)
                FinanceFormPickerField(
                    label: L10n.financeRequestPurchaseDate,
                    value: date.map { settlementDate($0) } ?? "",
                    icon: Icons.event_rounded,
                    trailing: nil,
                    error: autovalidate && date == nil ? L10n.settlementDetailDateRequired : nil,
                    onTap: busy ? nil : { Task { await pickDate() } }
                )
                Spacer().frame(height: 14)
                InputField(
                    text: $purchaseFrom,
                    decoration: decoration(
                        L10n.financeRequestPurchaseFrom,
                        accent: accent,
                        prefix: AnyView(Icon(Icons.storefront_rounded, size: 20))
                    ),
                    textInputAction: .next,
                    textCapitalization: .words,
                    enabled: !busy
                )
                Spacer().frame(height: 14)
                HStack(alignment: .top, spacing: 0) {
                    FinanceFormPickerField(
                        label: L10n.financeRequestCurrency,
                        value: currencyLabel(options),
                        icon: nil,
                        trailing: Icons.arrow_drop_down_rounded,
                        error: autovalidate ? currencyValidation(options) : nil,
                        onTap: busy ? nil : { Task { await pickCurrency(options) } }
                    )
                    .frame(width: 120)
                    .readGlobalFrame($currencyFrame)
                    Spacer().frame(width: 10)
                    Group {
                        if isDetail {
                            FinanceFormPickerField(
                                label: L10n.financeRequestAmount,
                                value: L10n.financeRequestAmountFromDetails,
                                valueStyle: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white60 : AppColors.textSecondary),
                                valueLineLimit: nil,
                                icon: nil,
                                trailing: nil,
                                onTap: nil
                            )
                        } else {
                            InputField(
                                text: $amountText,
                                decoration: decoration(
                                    L10n.financeRequestAmount,
                                    accent: accent,
                                    error: autovalidate ? amountValidation : nil
                                ),
                                keyboardType: .number,
                                enabled: !busy,
                                onChanged: { value in
                                    let formatted = financeThousands(value)
                                    if formatted != value { amountText = formatted }
                                }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                Spacer().frame(height: 14)
                billField(provider.kind, busy: busy)
                Spacer().frame(height: 14)
                FinanceFormPickerField(
                    label: L10n.financeRequestClient,
                    value: client?.name,
                    icon: Icons.business_rounded,
                    trailing: Icons.expand_more_rounded,
                    error: autovalidate && client == nil ? L10n.financeRequestClientRequired : nil,
                    onTap: busy ? nil : { Task { await pickClient(options) } }
                )
                Spacer().frame(height: 14)
                FinanceFormPickerField(
                    label: L10n.financeRequestProject,
                    value: project?.name ?? L10n.financeRequestNoProject,
                    icon: Icons.folder_special_rounded,
                    trailing: Icons.expand_more_rounded,
                    onTap: busy ? nil : { Task { await pickProject(options) } }
                )
                if provider.kind.hasUrgency {
                    Spacer().frame(height: 16)
                    segmented(
                        label: L10n.financeRequestUrgency,
                        items: [
                            ("normal", L10n.financeRequestUrgencyNormal),
                            ("urgent", L10n.financeRequestUrgencyUrgent),
                        ],
                        value: urgency,
                        onChanged: { urgency = $0 },
                        accent: accent,
                        enabled: !busy,
                        isDark: isDark
                    )
                }
                Spacer().frame(height: 16)
                segmented(
                    label: L10n.financeRequestPaymentType,
                    items: [
                        ("cash", L10n.financeRequestPaymentCash),
                        ("transfer", L10n.financeRequestPaymentTransfer),
                    ],
                    value: paymentType,
                    onChanged: { paymentType = $0 },
                    accent: accent,
                    enabled: !busy,
                    isDark: isDark
                )
                if transfer {
                    Spacer().frame(height: 14)
                    InputField(
                        text: $payee,
                        decoration: decoration(
                            L10n.financeRequestPayee,
                            accent: accent,
                            prefix: AnyView(Icon(Icons.person_outline_rounded, size: 20)),
                            error: autovalidate ? transferValidation(payee) : nil
                        ),
                        textInputAction: .next,
                        textCapitalization: .words,
                        enabled: !busy,
                        onSubmitted: { _ in bankFocused = true }
                    )
                    Spacer().frame(height: 14)
                    InputField(
                        text: $bankName,
                        decoration: decoration(
                            L10n.financeRequestBankName,
                            accent: accent,
                            prefix: AnyView(Icon(Icons.account_balance_rounded, size: 20)),
                            error: autovalidate ? transferValidation(bankName) : nil
                        ),
                        textInputAction: .next,
                        textCapitalization: .characters,
                        enabled: !busy,
                        focus: $bankFocused,
                        onSubmitted: { _ in accountFocused = true }
                    )
                    Spacer().frame(height: 14)
                    InputField(
                        text: $bankAccount,
                        decoration: decoration(
                            L10n.financeRequestBankAccount,
                            accent: accent,
                            prefix: AnyView(Icon(Icons.numbers_rounded, size: 20)),
                            error: autovalidate ? transferValidation(bankAccount) : nil
                        ),
                        keyboardType: .number,
                        enabled: !busy,
                        focus: $accountFocused,
                        onChanged: { value in
                            let digits = financeFormDigits(value)
                            let limited = digits.count <= 30 ? digits : (previousAccount.count == 30 ? previousAccount : String(digits.prefix(30)))
                            if limited != value { bankAccount = limited }
                        }
                    )
                }
                Spacer().frame(height: 14)
                InputField(
                    text: $notes,
                    decoration: decoration(L10n.financeRequestDescription, accent: accent),
                    textCapitalization: .sentences,
                    maxLines: 5,
                    minLines: 2,
                    enabled: !busy
                )
                if let error {
                    Spacer().frame(height: 14)
                    Text(error)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.error))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.error.withValues(alpha: 0.1)))
                }
            }
            .padding(EdgeInsets.fromLTRB(16, 8, 16, 24))
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.never)
    }

    private func bottomBar(isDark: Bool, accent: Color, busy: Bool) -> some View {
        FinanceFormFilledButton(
            backgroundColor: accent,
            foregroundColor: AppGlass.labelOn(colorScheme, accent),
            disabledBackgroundColor: accent.withValues(alpha: 0.6),
            height: 50,
            radius: 12,
            onPressed: busy ? nil : { Task { await save() } }
        ) {
            if busy {
                CircularProgressIndicator(color: .white, strokeWidth: 2.4, size: 22)
            } else {
                Text(L10n.save).style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 10, 16, 12))
        .frame(maxWidth: .infinity)
    }
}

private struct FinanceFormPopBlocker: ViewModifier {
    let blocked: Bool
    @State private var counted = false

    func body(content: Content) -> some View {
        content
            .onChange(of: blocked, initial: true) { _, value in sync(value) }
            .onDisappear { sync(false) }
    }

    private func sync(_ value: Bool) {
        guard value != counted else { return }
        counted = value
        AppRouter.shared.popGestureBlockers = max(0, AppRouter.shared.popGestureBlockers + (value ? 1 : -1))
    }
}

private struct FinanceFormPickerField: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let value: String?
    var valueStyle: TextStyle? = nil
    var valueLineLimit: Int? = 1
    let icon: IconData?
    let trailing: IconData?
    var error: String? = nil
    let onTap: (() -> Void)?

    var body: some View {
        let isDark = colorScheme == .dark
        let dropdown = trailing == Icons.arrow_drop_down_rounded
        OutlinedPickerField(
            label: label,
            isEmpty: value == nil,
            prefixIcon: icon,
            trailing: dropdown ? .dropdownArrow : (trailing.map { .icon($0) } ?? .none),
            minContentHeight: dropdown ? 24 : 0,
            fill: isDark ? Color.white.withValues(alpha: 0.04) : AppColors.surface,
            borderColor: AppGlass.of(colorScheme).sep,
            errorText: error,
            onTap: onTap
        ) {
            Text(value ?? "")
                .style(valueStyle ?? (dropdown ? TextStyle.titleMedium.copyWith(fontFamily: .w400, color: MaterialScheme.of(colorScheme).onSurface) : TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary)))
                .lineLimit(valueLineLimit)
        }
    }
}

private struct FinanceFormFilledButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let backgroundColor: Color
    var foregroundColor: Color? = nil
    let disabledBackgroundColor: Color
    let height: CGFloat
    let radius: CGFloat
    let onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let fg = enabled ? (foregroundColor ?? scheme.onPrimary) : scheme.onSurface.withValues(alpha: 0.38)
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
                .iconTheme(color: fg, size: 18)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
                .background(RoundedRectangle(cornerRadius: radius).fill(enabled ? backgroundColor : disabledBackgroundColor))
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: radius))
        .disabled(!enabled)
    }
}
