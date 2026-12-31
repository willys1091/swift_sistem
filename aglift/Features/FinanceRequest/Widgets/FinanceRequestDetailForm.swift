import SwiftUI

@MainActor
@discardableResult
func showFinanceRequestDetailForm(_ provider: FinanceRequestViewModel, headerId: Int, detail: SettlementDetailModel? = nil) async -> Bool? {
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
        FinanceRequestDetailFormSheet(headerId: headerId, detail: detail)
            .environment(provider)
    } as? Bool
}

private func financeDigits(_ text: String) -> String {
    String(text.filter { $0.isASCII && $0.isNumber })
}

private func financeGrouped(_ digits: String) -> String {
    guard let value = Int(digits) else { return "" }
    return CurrencyFormatter.toNumber(value)
}

private struct FinanceRequestDetailFormSheet: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom

    let headerId: Int
    let detail: SettlementDetailModel?

    @State private var remarks: String
    @State private var amountText: String
    @State private var categoryId: Int?
    @State private var date: DateTime?
    @State private var saving = false
    @State private var autovalidate = false
    @State private var error: String?
    @State private var categoriesError: String?
    @State private var categoryFrame: CGRect = .zero
    @FocusState private var amountFocused: Bool

    init(headerId: Int, detail: SettlementDetailModel?) {
        self.headerId = headerId
        self.detail = detail
        _remarks = State(initialValue: detail?.remarks ?? "")
        _amountText = State(initialValue: detail.map { $0.amount > 0 ? CurrencyFormatter.toNumber(Int($0.amount.rounded())) : "" } ?? "")
        _categoryId = State(initialValue: detail?.categoryId)
        let now = DateTime.now()
        _date = State(initialValue: detail?.estdate ?? DateTime(now.year, now.month, now.day))
    }

    private var amount: Double? {
        Double(financeDigits(amountText))
    }

    private var categoryValid: Bool {
        provider.detailCategories.contains { $0.id == categoryId }
    }

    private var categoryErrorText: String? {
        if autovalidate && !categoryValid { return L10n.settlementDetailCategoryRequired }
        return categoriesError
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

    private func decoration(_ label: String, accent: Color, hint: String? = nil, prefix: AnyView?, prefixMinWidth: CGFloat = 48, error: String?) -> InputDecoration {
        let isDark = colorScheme == .dark
        return InputDecoration(
            hintText: hint,
            labelText: label,
            prefixIcon: prefix,
            filled: true,
            fillColor: isDark ? Color.white.withValues(alpha: 0.04) : AppColors.background,
            border: .outline(radius: 12, color: .clear, width: 0),
            enabledBorder: .outline(radius: 12, color: AppGlass.of(colorScheme).sep, width: 1),
            focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : accent, width: 1.6),
            errorText: error,
            prefixIconMinWidth: prefixMinWidth
        )
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let accent = AppColors.primary
        let categories = provider.detailCategories
        GlassSurface(borderRadius: .vertical(top: 22), fill: AppGlass.of(colorScheme).sheet, blur: 30, elevated: false) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SettlementSheetHandle()
                        .padding(.bottom, 14)
                    Text(detail == nil ? L10n.settlementDetailFormAdd : L10n.settlementDetailFormEdit)
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: fg))
                    Spacer().frame(height: 16)
                    FinancePickerField(
                        label: L10n.settlementDetailCategory,
                        value: provider.detailCategoryName(categoryId) ?? "",
                        icon: Icons.category_rounded,
                        trailing: Icons.arrow_drop_down_rounded,
                        error: categoryErrorText,
                        enabled: !saving
                    ) {
                        Task { await pickCategory(categories) }
                    }
                    .readGlobalFrame($categoryFrame)
                    Spacer().frame(height: 14)
                    InputField(
                        text: $remarks,
                        decoration: decoration(
                            L10n.settlementDetailRemarks,
                            accent: accent,
                            hint: L10n.settlementDetailRemarksHint,
                            prefix: AnyView(Icon(Icons.notes_rounded, size: 20)),
                            error: remarksError
                        ),
                        textInputAction: .next,
                        textCapitalization: .sentences,
                        enabled: !saving,
                        onSubmitted: { _ in amountFocused = true }
                    )
                    Spacer().frame(height: 14)
                    InputField(
                        text: $amountText,
                        decoration: decoration(
                            L10n.settlementDetailAmount,
                            accent: accent,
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
                        focus: $amountFocused,
                        onChanged: { value in
                            let digits = String(financeDigits(value).prefix(15))
                            let formatted = digits.isEmpty ? "" : financeGrouped(digits)
                            if formatted != value { amountText = formatted }
                        }
                    )
                    Spacer().frame(height: 14)
                    FinancePickerField(
                        label: L10n.settlementDetailDate,
                        value: date.map { settlementDate($0) } ?? "",
                        icon: Icons.event_rounded,
                        trailing: nil,
                        error: dateError,
                        enabled: !saving
                    ) {
                        Task { await pickDate() }
                    }
                    if let error {
                        Spacer().frame(height: 14)
                        Text(error)
                            .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.error))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.error.withValues(alpha: 0.1)))
                    }
                    Spacer().frame(height: 20)
                    FinanceFilledButton(
                        backgroundColor: accent,
                        foregroundColor: AppGlass.labelOn(colorScheme, accent),
                        disabledBackgroundColor: accent.withValues(alpha: 0.6),
                        height: 50,
                        radius: 12,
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
        .task {
            if provider.detailCategories.isEmpty {
                categoriesError = await provider.fetchDetailCategories()
            }
        }
    }

    private func pickCategory(_ categories: [SettlementCategory]) async {
        guard !categories.isEmpty else { return }
        let picked = await PopupMenu.show(
            anchor: categoryFrame,
            items: categories.map { category in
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
        guard let categoryId, categoryValid,
              !remarks.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let amount, amount > 0, let date else {
            AccessibilityNotification.Announcement(categoryErrorText ?? remarksError ?? amountError ?? dateError ?? "").post()
            return
        }
        saving = true
        error = nil
        let failure = await provider.saveDetail(
            headerId: headerId,
            detailId: detail?.id,
            categoryId: categoryId,
            remarks: remarks.trimmingCharacters(in: .whitespacesAndNewlines),
            amount: amount,
            estdate: DateFormat("yyyy-MM-dd").format(date)
        )
        guard modal?.isShown ?? false else { return }
        if failure == nil {
            modal?.pop(true)
            return
        }
        saving = false
        error = failure
        if let failure { AccessibilityNotification.Announcement(failure).post() }
    }
}

struct FinancePickerField: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let value: String
    let icon: IconData?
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

private struct FinanceFilledButton<Label: View>: View {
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
