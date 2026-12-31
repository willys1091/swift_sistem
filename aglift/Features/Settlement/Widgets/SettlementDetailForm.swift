import SwiftUI

struct SettlementDetailFormResult {
    let billWarning: String?
}

@MainActor
@discardableResult
func showSettlementDetailForm(settlementId: Int, detail: SettlementDetailModel? = nil) async -> SettlementDetailFormResult? {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    return await Presenter.showModalBottomSheet(
        isScrollControlled: true,
        // Sheet kaca dengan blur seperti sheet filter: tanpa blur, tulisan halaman
        // di belakangnya ikut terbaca di sela dan di dalam kolom.
        backgroundColor: .clear,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        useSafeArea: true,
        topRadius: 0
    ) {
        SettlementDetailFormSheet(settlementId: settlementId, detail: detail)
    } as? SettlementDetailFormResult
}

private func settlementGrouped(_ digits: String) -> String {
    guard let value = Int(digits) else { return "" }
    return CurrencyFormatter.toNumber(value)
}

private struct SettlementDetailFormSheet: View {
    @Environment(SettlementViewModel.self) private var provider
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.screenSize) private var screenSize
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom

    let settlementId: Int
    let detail: SettlementDetailModel?

    @State private var remarks: String
    @State private var amountText: String
    @State private var categoryId: Int?
    @State private var date: DateTime?
    @State private var bill: BillUpload?
    @State private var saving = false
    @State private var autovalidate = false
    @State private var error: String?
    @State private var categoriesError: String?
    @State private var categoryFrame: CGRect = .zero

    init(settlementId: Int, detail: SettlementDetailModel?) {
        self.settlementId = settlementId
        self.detail = detail
        _remarks = State(initialValue: detail?.remarks ?? "")
        _amountText = State(initialValue: detail.map { $0.amount > 0 ? CurrencyFormatter.toNumber(Int($0.amount.rounded())) : "" } ?? "")
        _categoryId = State(initialValue: detail?.categoryId)
        let now = DateTime.now()
        _date = State(initialValue: detail?.estdate ?? DateTime(now.year, now.month, now.day))
    }

    private var amount: Double? {
        Double(amountText.filter(\.isNumber))
    }

    private var categoryErrorText: String? {
        if let categoriesError { return categoriesError }
        guard autovalidate else { return nil }
        return provider.categories.contains { $0.id == categoryId } ? nil : L10n.settlementDetailCategoryRequired
    }

    private var remarksError: String? {
        autovalidate && remarks.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? L10n.settlementDetailRemarksRequired : nil
    }

    private var amountError: String? {
        autovalidate && (amount ?? 0) <= 0 ? L10n.settlementDetailAmountRequired : nil
    }

    private var dateError: String? {
        autovalidate && date == nil ? L10n.settlementDetailDateRequired : nil
    }

    private var billMissing: Bool { detail == nil && bill == nil }

    private func decoration(_ label: String, hint: String? = nil, prefix: AnyView?, prefixMinWidth: CGFloat = 48, error: String?) -> InputDecoration {
        let isDark = colorScheme == .dark
        return InputDecoration(
            hintText: hint,
            labelText: label,
            prefixIcon: prefix,
            filled: true,
            fillColor: isDark ? Color.white.withValues(alpha: 0.04) : AppColors.background,
            border: .outline(radius: 12, color: .clear, width: 0),
            enabledBorder: .outline(radius: 12, color: AppGlass.of(colorScheme).sep, width: 1),
            focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.6),
            errorText: error,
            prefixIconMinWidth: prefixMinWidth
        )
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        GlassSurface(borderRadius: .vertical(top: 22), fill: AppGlass.of(colorScheme).sheet, blur: 30, elevated: false) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SettlementSheetHandle()
                        .padding(.bottom, 14)
                    Text(detail == nil ? L10n.settlementDetailFormAdd : L10n.settlementDetailFormEdit)
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: fg))
                    Spacer().frame(height: 16)
                    SettlementPickerField(
                        label: L10n.settlementDetailCategory,
                        value: provider.categoryName(categoryId) ?? "",
                        icon: Icons.category_rounded,
                        trailing: Icons.arrow_drop_down_rounded,
                        error: categoryErrorText,
                        enabled: !saving
                    ) {
                        Task { await pickCategory() }
                    }
                    .readGlobalFrame($categoryFrame)
                    Spacer().frame(height: 14)
                    InputField(
                        text: $remarks,
                        decoration: decoration(
                            L10n.settlementDetailRemarks,
                            hint: L10n.settlementDetailRemarksHint,
                            prefix: AnyView(Icon(Icons.notes_rounded, size: 20)),
                            error: remarksError
                        ),
                        textInputAction: .next,
                        textCapitalization: .sentences,
                        enabled: !saving
                    )
                    Spacer().frame(height: 14)
                    InputField(
                        text: $amountText,
                        decoration: decoration(
                            L10n.settlementDetailAmount,
                            prefix: AnyView(
                                Text("Rp")
                                    .style(TextStyle(fontWeight: .w700))
                                    .padding(.leading, 14)
                                    .padding(.trailing, 6)
                            ),
                            prefixMinWidth: 0,
                            error: amountError
                        ),
                        keyboardType: .number,
                        enabled: !saving,
                        onChanged: { value in
                            let digits = String(value.filter(\.isNumber).prefix(15))
                            let formatted = digits.isEmpty ? "" : settlementGrouped(digits)
                            if formatted != value { amountText = formatted }
                        }
                    )
                    Spacer().frame(height: 14)
                    SettlementPickerField(
                        label: L10n.settlementDetailDate,
                        value: date.map { settlementDate($0) } ?? "",
                        icon: Icons.event_rounded,
                        trailing: nil,
                        error: dateError,
                        enabled: !saving
                    ) {
                        Task { await pickDate() }
                    }
                    Spacer().frame(height: 14)
                    BillAttachmentField(
                        label: detail == nil || detail?.bill != nil ? L10n.financeBill : L10n.financeBillOptional,
                        accent: AppColors.primary,
                        picked: bill,
                        currentName: detail?.bill,
                        currentUrl: detail?.billUrl,
                        enabled: !saving,
                        errorText: autovalidate && billMissing ? L10n.financeBillRequired : nil,
                        fillColor: isDark ? Color.white.withValues(alpha: 0.04) : AppColors.background,
                        onPicked: { bill = $0 },
                        onRemove: { bill = nil }
                    )
                    if let error {
                        Spacer().frame(height: 14)
                        Text(error)
                            .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.error))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.error.withValues(alpha: 0.1)))
                    }
                    Spacer().frame(height: 20)
                    ElevatedButtonView(
                        backgroundColor: saving ? AppColors.primary.withValues(alpha: 0.6) : AppColors.primary,
                        foregroundColor: AppGlass.labelOn(colorScheme, AppColors.primary) ?? MaterialScheme.of(colorScheme).onPrimary,
                        minHeight: 50,
                        elevation: 0,
                        onPressed: saving ? nil : { Task { await save() } }
                    ) {
                        if saving {
                            CircularProgressIndicator(color: .white, strokeWidth: 2.4, size: 22)
                        } else {
                            Text(L10n.save).style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
                        }
                    }
                }
                .padding(EdgeInsets.fromLTRB(20, 10, 20, 16 + screenPadding.bottom))
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, viewInsetsBottom)
            .frame(maxWidth: .infinity)
        }
        .modifier(SettlementSheetSavingGuard(active: saving, height: screenSize.height))
        .task {
            if provider.categories.isEmpty || provider.categoriesFor != settlementId {
                categoriesError = await provider.fetchCategories(settlementId: settlementId)
            }
        }
    }

    private func pickCategory() async {
        guard !provider.categories.isEmpty else { return }
        let picked = await PopupMenu.show(
            anchor: categoryFrame,
            items: provider.categories.map { category in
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

    private func pickDate() async {
        let now = DateTime.now()
        if let picked = await subTaskShowDatePicker(
            initialDate: date ?? now,
            firstDate: DateTime(now.year - 5),
            lastDate: DateTime(now.year + 1, 12, 31)
        ) {
            date = picked
        }
    }

    private func save() async {
        autovalidate = true
        guard let categoryId, provider.categories.contains(where: { $0.id == categoryId }),
              !remarks.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let amount, amount > 0, let date, !billMissing else {
            if let first = categoryErrorText ?? remarksError ?? amountError ?? dateError {
                AccessibilityNotification.Announcement(first).post()
            }
            return
        }
        saving = true
        error = nil
        let (failure, billWarning) = await provider.saveDetail(
            settlementId: settlementId,
            detailId: detail?.id,
            categoryId: categoryId,
            remarks: remarks.trimmingCharacters(in: .whitespacesAndNewlines),
            amount: amount,
            estdate: DateFormat("yyyy-MM-dd").format(date),
            bill: bill
        )
        if failure == nil {
            modal?.pop(SettlementDetailFormResult(billWarning: billWarning))
            return
        }
        saving = false
        error = failure
        if let failure { AccessibilityNotification.Announcement(failure).post() }
    }
}

private struct SettlementSheetSavingGuard: ViewModifier {
    let active: Bool
    let height: CGFloat

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if active {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture {}
            }
            content
        }
        .frame(height: active ? height : nil)
        .gesture(DragGesture(), including: active ? .all : .subviews)
    }
}

private struct SettlementPickerField: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let value: String
    let icon: IconData
    let trailing: IconData?
    let error: String?
    let enabled: Bool
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let dropdown = trailing != nil
        OutlinedPickerField(
            label: label,
            isEmpty: dropdown && value.isEmpty,
            prefixIcon: icon,
            trailing: dropdown ? .dropdownArrow : .none,
            minContentHeight: dropdown ? 24 : 0,
            fill: isDark ? Color.white.withValues(alpha: 0.04) : AppColors.background,
            borderColor: AppGlass.of(colorScheme).sep,
            errorText: error,
            enabled: enabled,
            onTap: enabled ? onTap : nil
        ) {
            Text(value)
                .style(dropdown ? TextStyle.titleMedium.copyWith(fontFamily: .w400, color: MaterialScheme.of(colorScheme).onSurface) : TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary))
                .lineLimit(1)
        }
    }
}
