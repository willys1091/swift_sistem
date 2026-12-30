import SwiftUI

private func financeRequestScoped<V: View>(_ kind: FinanceRequestKind, _ child: V) -> some View {
    child.environment(AppDependencies.shared.financeRequest.of(kind))
}

@MainActor
func openFinanceRequests(_ kind: FinanceRequestKind) async {
    await AppRouter.shared.pushForResult(financeRequestScoped(kind, FinanceRequestScreen()))
}

@MainActor
func openFinanceRequestDetail(_ kind: FinanceRequestKind, id: Int) async {
    await AppRouter.shared.pushForResult(financeRequestScoped(kind, FinanceRequestDetailScreen(requestId: id)))
}

@MainActor
func openFinanceRequestCreate(_ kind: FinanceRequestKind) async {
    let mounted = AppRouter.shared.mountedCheck()
    let created = await AppRouter.shared.pushForResult(financeRequestScoped(kind, FinanceRequestFormScreen()), as: FinanceRequestFormResult.self)
    guard let created, mounted() else { return }
    if let warning = created.billWarning {
        CustomSnackbar.show(message: L10n.financeBillSavedWithWarning(warning), type: .warning, duration: 5)
    }
    await openFinanceRequestDetail(kind, id: created.model.id)
}

private func financeDecimal(_ value: Double, digits: Int) -> String {
    let f = NumberFormatter()
    f.locale = Locale(identifier: "id_ID")
    f.numberStyle = .decimal
    f.groupingSeparator = "."
    f.decimalSeparator = ","
    f.usesGroupingSeparator = true
    f.minimumFractionDigits = digits
    f.maximumFractionDigits = digits
    f.roundingMode = .halfUp
    return f.string(from: NSNumber(value: value)) ?? ""
}

func financeMoney(_ value: Double, symbol: String? = nil) -> String {
    let s = (symbol ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty || s == "Rp" { return CurrencyFormatter.toRupiah(value) }
    let digits = value.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
    return "\(s) \(financeDecimal(value, digits: digits))"
}

@MainActor
func showFinanceOptionPicker(
    title: String,
    options: [FinanceOption],
    accent: Color,
    selectedId: Int? = nil,
    noneLabel: String? = nil
) async -> FinanceOption? {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    return await Presenter.showModalBottomSheet(
        isScrollControlled: true,
        backgroundColor: .clear,
        useSafeArea: true,
        topRadius: 0
    ) {
        FinanceOptionPickerSheet(
            title: title,
            options: options,
            accent: accent,
            selectedId: selectedId,
            noneLabel: noneLabel
        )
    } as? FinanceOption
}

private struct FinanceOptionPickerSheet: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom

    let title: String
    let options: [FinanceOption]
    let accent: Color
    let selectedId: Int?
    let noneLabel: String?

    @State private var searchText = ""
    @State private var query = ""

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let q = query.lowercased()
        let filtered = options.filter { o in
            q.isEmpty || o.name.lowercased().contains(q) || (o.hint ?? "").lowercased().contains(q)
        }
        let available = screenSize.height - Presenter.windowSafeAreaInsets().top - viewInsetsBottom
        let height = max(0, min(screenSize.height * 0.72, available))

        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Colors.white24 : AppColors.grey300)
                .frame(width: 40, height: 4)
                .padding(.top, 10)
                .padding(.bottom, 12)
            Text(title)
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: fg))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
            InputField(
                text: $searchText,
                decoration: InputDecoration(
                    hintText: L10n.financeRequestSearch,
                    prefixIcon: AnyView(Icon(Icons.search_rounded, size: 20)),
                    filled: true,
                    fillColor: isDark ? Color.white.withValues(alpha: 0.05) : AppColors.background,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: .outline(radius: 12, color: nil, width: 0),
                    isDense: true
                ),
                textInputAction: .search,
                onChanged: { v in query = v.trimmingCharacters(in: .whitespacesAndNewlines) }
            )
            .padding(EdgeInsets.fromLTRB(16, 12, 16, 8))
            ScrollView {
                LazyVStack(spacing: 0) {
                    if let noneLabel, q.isEmpty {
                        FinanceOptionTile(label: noneLabel, hint: nil, selected: selectedId == nil, accent: accent) {
                            modal?.pop(FinanceOption(id: 0, name: ""))
                        }
                    }
                    ForEach(filtered) { option in
                        FinanceOptionTile(label: option.name, hint: option.hint, selected: option.id == selectedId, accent: accent) {
                            modal?.pop(option)
                        }
                    }
                    if filtered.isEmpty {
                        Text(L10n.financeRequestNoMatch)
                            .style(TextStyle(color: isDark ? Colors.white54 : AppColors.textSecondary))
                            .frame(maxWidth: .infinity)
                            .padding(28)
                    }
                }
                .padding(.bottom, 16 + safeBottom)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.never)
            .frame(maxHeight: .infinity)
        }
        .frame(height: height)
        .padding(.bottom, viewInsetsBottom)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22)
                .fill(AppGlass.of(colorScheme).sheet)
        )
    }
}

private struct FinanceOptionTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let hint: String?
    let selected: Bool
    let accent: Color
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let scheme = MaterialScheme.of(colorScheme)
        let subtitle = (hint ?? "").isEmpty ? nil : hint
        InkWell(radius: 0, onTap: onTap) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(label)
                        .style(TextStyle.bodyLarge.copyWith(
                            fontSize: AppFontSize.body,
                            fontWeight: selected ? .w700 : .w500,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                    if let subtitle {
                        Text(subtitle)
                            .style(TextStyle.bodyMedium.copyWith(fontSize: AppFontSize.small, color: scheme.onSurfaceVariant))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if selected {
                    Spacer().frame(width: 16)
                    Icon(Icons.check_rounded, size: 24, color: AppGlass.of(colorScheme).accentInk(accent))
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: subtitle == nil ? 56 : 72)
            .contentShape(Rectangle())
        }
    }
}
