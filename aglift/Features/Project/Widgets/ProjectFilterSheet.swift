import SwiftUI

func showProjectFilterSheet() async {
    let initial = AppDependencies.shared.project.filter
    await Presenter.showModalBottomSheet(
        isScrollControlled: true,
        backgroundColor: .clear,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        useSafeArea: true,
        topRadius: 0
    ) {
        ProjectFilterSheetView(initialDraft: initial)
    }
}

private struct ProjectFilterSheetView: View {
    @Environment(ProjectViewModel.self) private var provider
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding
    @State private var draft: ProjectFilter

    init(initialDraft: ProjectFilter) {
        _draft = State(initialValue: initialDraft)
    }

    private func apply() {
        provider.applyFilter(draft)
        modal?.pop()
    }

    private func reset() {
        draft = ProjectFilter(search: draft.search)
    }

    var body: some View {
        let available = screenSize.height - Presenter.windowSafeAreaInsets().top
        sheet
            .frame(height: available * 0.7)
            .modifier(SheetTapAbsorber(height: available))
    }

    private var sheet: some View {
        let isDark = colorScheme == .dark
        let bgColor = AppGlass.of(colorScheme).fill
        let bottomPad = screenPadding.bottom
        return GlassSurface(borderRadius: .vertical(top: 24), fill: AppGlass.of(colorScheme).sheet, blur: 30, elevated: false) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isDark ? Color.white.withValues(alpha: 0.15) : AppColors.grey300)
                    .frame(width: 40, height: 4)
                    .padding(.top, 12)
                HStack(spacing: 0) {
                    Text(L10n.filterTitle)
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
                    Spacer(minLength: 0)
                    if draft.activeCount > 0 {
                        Text(L10n.filterActiveCount(draft.activeCount))
                            .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
                            .padding(EdgeInsets.symmetric(horizontal: 8 + 1, vertical: 4 + 1))
                            .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.primary.withValues(alpha: 0.12)))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1))
                            .padding(.trailing, 8)
                    }
                    FilterTextButton(onPressed: reset) {
                        Text(L10n.filterReset)
                            .style(TextStyle(fontWeight: .w600, color: AppGlass.of(colorScheme).sheetAccentInk(AppColors.error)))
                    }
                }
                .padding(EdgeInsets.fromLTRB(20, 16, 16, 4))
                FDivider(height: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        StatusSection(draft: draft, isDark: isDark, onChange: { draft = $0 })
                        sectionDivider(isDark)
                        DateRangeSection(draft: draft, isDark: isDark, onChange: { draft = $0 })
                        sectionDivider(isDark)
                        SortSection(draft: draft, isDark: isDark, onChange: { draft = $0 })
                        Spacer().frame(height: 16)
                    }
                    .padding(EdgeInsets.fromLTRB(20, 16, 20, 8))
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: .infinity)
                ElevatedButtonView(
                    backgroundColor: AppColors.primary,
                    foregroundColor: .white,
                    minHeight: 48,
                    radius: 14,
                    padding: EdgeInsets.symmetric(vertical: 14),
                    fullWidth: true,
                    elevation: 0,
                    onPressed: apply
                ) {
                    Text(L10n.filterApply)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
                }
                .padding(EdgeInsets.fromLTRB(20, 12 + 1, 20, bottomPad + 16))
                .frame(maxWidth: .infinity)
                .background(bgColor)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(AppGlass.of(colorScheme).sep)
                        .frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func sectionDivider(_ isDark: Bool) -> some View {
        FDivider(height: 1, color: AppGlass.of(isDark ? .dark : .light).sep)
            .padding(.vertical, 16)
    }
}

private struct FilterTextButton<Label: View>: View {
    var foregroundColor: Color? = nil
    let onPressed: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        TextButtonView(
            foregroundColor: foregroundColor,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minHeight: 40,
            radius: 20,
            onPressed: onPressed
        ) {
            label().frame(minWidth: 40)
        }
        .frame(minHeight: 48)
    }
}

private struct SectionTitle: View {
    let title: String
    let isDark: Bool

    var body: some View {
        Text(title)
            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isDark ? Colors.white70 : AppColors.textSecondary, letterSpacing: 0.3))
            .padding(.bottom, 10)
    }
}

private struct StatusSection: View {
    let draft: ProjectFilter
    let isDark: Bool
    let onChange: (ProjectFilter) -> Void

    private static let statuses = [
        "not started",
        "in progress",
        "on hold",
        "completed",
        "cancelled",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: L10n.filterStatus, isDark: isDark)
            Wrap(spacing: 8, runSpacing: 8) {
                FilterChip(
                    label: L10n.filterAll,
                    color: AppColors.primary,
                    isActive: draft.status == nil,
                    isDark: isDark,
                    onTap: { onChange(draft.copyWith(status: .some(nil))) },
                    dot: false
                )
                ForEach(Self.statuses, id: \.self) { s in
                    FilterChip(
                        label: projectStatusLabel(s),
                        color: projectStatusColor(s),
                        isActive: draft.status == s,
                        isDark: isDark,
                        onTap: { onChange(draft.copyWith(status: .some(s))) }
                    )
                }
            }
        }
    }
}

private struct FilterChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color
    let isActive: Bool
    let isDark: Bool
    let onTap: () -> Void
    var dot = true

    var body: some View {
        HStack(spacing: 0) {
            if dot {
                Circle()
                    .fill(isActive ? color : color.withValues(alpha: 0.8))
                    .frame(width: 7, height: 7)
                Spacer().frame(width: 6)
            }
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: isActive ? .w700 : .w500, color: isActive ? AppGlass.of(colorScheme).chipInk(color) : AppGlass.of(colorScheme).ink2))
        }
        .padding(EdgeInsets.symmetric(horizontal: 15.5, vertical: 9.5))
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(isActive ? color.withValues(alpha: isDark ? 0.22 : 0.12) : (isDark ? Color.white.withValues(alpha: 0.04) : AppColors.grey100))
                .animation(.linear(duration: 0.18), value: isActive)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(isActive ? color.withValues(alpha: 0.5) : Colors.transparent, lineWidth: 1.5)
                .animation(.linear(duration: 0.18), value: isActive)
        )
        .contentShape(Rectangle())
        .pressable(haptic: .selection, action: onTap)
    }
}

private struct DateRangeSection: View {
    let draft: ProjectFilter
    let isDark: Bool
    let onChange: (ProjectFilter) -> Void

    private static var fmt: DateFormat { DateFormat("d MMM yyyy", AppDateFormatter.localeTag) }
    private static let paramFmt = DateFormat("yyyy-MM-dd")

    private func pick(_ isFrom: Bool) async {
        let now = DateTime.now()
        let fromDate = draft.from != nil ? DateTime.tryParse(draft.from!) : nil
        let toDate = draft.to != nil ? DateTime.tryParse(draft.to!) : nil

        let initial = isFrom ? (fromDate ?? now) : (toDate ?? now)
        let firstDate = isFrom ? DateTime(now.year - 3) : (fromDate ?? DateTime(now.year - 3))

        let lastDate = DateTime(now.year + 1)
        let clamped = initial.isBefore(firstDate)
            ? firstDate
            : (initial.isAfter(lastDate) ? lastDate : initial)

        let picked = await showProjectFilterDatePicker(
            initialDate: clamped,
            firstDate: firstDate,
            lastDate: lastDate
        )
        guard let picked else { return }
        let str = Self.paramFmt.format(picked)
        if isFrom {
            let newTo: String? = (toDate != nil && picked.isAfter(toDate!)) ? nil : draft.to
            onChange(draft.copyWith(from: .some(str), to: .some(newTo)))
        } else {
            onChange(draft.copyWith(to: .some(str)))
        }
    }

    var body: some View {
        let fromDate = draft.from != nil ? DateTime.tryParse(draft.from!) : nil
        let toDate = draft.to != nil ? DateTime.tryParse(draft.to!) : nil
        let hasRange = fromDate != nil || toDate != nil
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SectionTitle(title: L10n.filterCreatedRange, isDark: isDark)
                Spacer(minLength: 0)
                if hasRange {
                    TextButtonView(
                        foregroundColor: AppGlass.of(isDark ? .dark : .light).sheetAccentInk(AppColors.error),
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        minWidth: 44,
                        minHeight: 32,
                        tapTarget: 0,
                        onPressed: { onChange(draft.copyWith(from: .some(nil), to: .some(nil))) }
                    ) {
                        Text(L10n.delete)
                            .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).sheetAccentInk(AppColors.error)))
                    }
                }
            }
            HStack(spacing: 0) {
                DateTile(
                    label: L10n.filterFrom,
                    value: fromDate.map { Self.fmt.format($0) },
                    isDark: isDark,
                    onTap: { Task { await pick(true) } }
                )
                .frame(maxWidth: .infinity)
                Icon(Icons.arrow_forward_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)
                    .padding(.horizontal, 10)
                DateTile(
                    label: L10n.filterTo,
                    value: toDate.map { Self.fmt.format($0) },
                    isDark: isDark,
                    onTap: { Task { await pick(false) } }
                )
                .frame(maxWidth: .infinity)
            }
        }
        #if DEBUG
        .onAppear {
            if let mode = DebugLaunch.consume("AGLIFT_FILTER_DATE") {
                if mode == "range" {
                    let now = DateTime.now()
                    onChange(draft.copyWith(from: Self.paramFmt.format(now.subtract(Duration(days: 7))), to: Self.paramFmt.format(now)))
                } else {
                    DebugLaunch.after(3.0) { Task { await pick(true) } }
                }
            }
        }
        #endif
    }
}

private struct DateTile: View {
    let label: String
    let value: String?
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let hasValue = value != nil
        HStack(spacing: 0) {
            Icon(Icons.calendar_today_rounded, size: 14, color: hasValue ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
            Spacer().frame(width: 6)
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w600, color: hasValue ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2))
                Spacer().frame(height: 2)
                Text(value ?? L10n.filterPickDate)
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        fontWeight: hasValue ? .w600 : .w400,
                        color: hasValue ? (isDark ? .white : AppColors.textPrimary) : AppGlass.of(isDark ? .dark : .light).ink2
                    ))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13.5)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(hasValue ? AppColors.primary.withValues(alpha: isDark ? 0.15 : 0.07) : (isDark ? Color.white.withValues(alpha: 0.04) : AppColors.grey100))
                .animation(.linear(duration: 0.18), value: hasValue)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(hasValue ? AppColors.primary.withValues(alpha: 0.35) : Colors.transparent, lineWidth: 1.5)
                .animation(.linear(duration: 0.18), value: hasValue)
        )
        .contentShape(Rectangle())
        .pressable(action: onTap)
    }
}

private struct SortSection: View {
    @Environment(\.colorScheme) private var colorScheme
    let draft: ProjectFilter
    let isDark: Bool
    let onChange: (ProjectFilter) -> Void

    var body: some View {
        let sortOptions: [(String, String)] = [
            ("created_at", L10n.filterSortCreatedAt),
            ("project_name", L10n.filterSortProjectName),
            ("status", L10n.filterSortStatus),
        ]
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: L10n.filterSort, isDark: isDark)
            Wrap(spacing: 8, runSpacing: 8) {
                ForEach(sortOptions, id: \.0) { opt in
                    let (value, label) = opt
                    let isActive = draft.sort == value
                    Text(label)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: isActive ? .w700 : .w500, color: isActive ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2))
                        .padding(EdgeInsets.symmetric(horizontal: 15.5, vertical: 9.5))
                        .background(
                            RoundedRectangle(cornerRadius: 20)
                                .fill(isActive ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1) : (isDark ? Color.white.withValues(alpha: 0.04) : AppColors.grey100))
                                .animation(.linear(duration: 0.18), value: isActive)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(isActive ? AppColors.primary.withValues(alpha: 0.5) : Colors.transparent, lineWidth: 1.5)
                                .animation(.linear(duration: 0.18), value: isActive)
                        )
                        .contentShape(Rectangle())
                        .pressable(haptic: .selection) { onChange(draft.copyWith(sort: value)) }
                }
            }
            Spacer().frame(height: 12)
            HStack(spacing: 0) {
                OrderBtn(
                    label: L10n.filterSortNewest,
                    icon: Icons.arrow_downward_rounded,
                    isActive: draft.order == "desc",
                    isDark: isDark,
                    onTap: { onChange(draft.copyWith(order: "desc")) }
                )
                Spacer().frame(width: 10)
                OrderBtn(
                    label: L10n.filterSortOldest,
                    icon: Icons.arrow_upward_rounded,
                    isActive: draft.order == "asc",
                    isDark: isDark,
                    onTap: { onChange(draft.copyWith(order: "asc")) }
                )
            }
        }
    }
}

private struct OrderBtn: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let icon: IconData
    let isActive: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Icon(icon, size: 14, color: isActive ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2)
            Spacer().frame(width: 6)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: isActive ? .w700 : .w500, color: isActive ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2))
        }
        .padding(EdgeInsets.symmetric(horizontal: 1.5, vertical: 11.5))
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isActive ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1) : (isDark ? Color.white.withValues(alpha: 0.04) : AppColors.grey100))
                .animation(.linear(duration: 0.18), value: isActive)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isActive ? AppColors.primary.withValues(alpha: 0.5) : Colors.transparent, lineWidth: 1.5)
                .animation(.linear(duration: 0.18), value: isActive)
        )
        .contentShape(Rectangle())
        .pressable(haptic: .selection, action: onTap)
    }
}

private func showProjectFilterDatePicker(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) async -> DateTime? {
    await Presenter.showDialog {
        ProjectFilterDatePickerDialog(initialDate: initialDate, firstDate: firstDate, lastDate: lastDate)
    } as? DateTime
}

private struct ProjectFilterDatePickerDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    let firstDate: DateTime
    let lastDate: DateTime
    @State private var selection: Date

    init(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) {
        self.firstDate = firstDate
        self.lastDate = lastDate
        _selection = State(initialValue: min(max(initialDate.date, firstDate.date), max(firstDate.date, lastDate.date)))
    }

    private var isId: Bool { L10n.languageCode == "id" }

    private var headline: String {
        let dt = DateTime(date: selection)
        return isId
            ? DateFormat("EEE, d MMM", "id_ID").format(dt)
            : DateFormat("EEE, MMM d", "en_US").format(dt)
    }

    private func confirm() {
        let c = DateTime.localCalendar.dateComponents([.year, .month, .day], from: selection)
        modal?.pop(DateTime(c.year ?? 1970, c.month ?? 1, c.day ?? 1))
    }

    var body: some View {
        let isDarkTheme = colorScheme == .dark
        let surface = isDarkTheme ? Color(hex: 0xFF121212) : Colors.white
        let onSurface = isDarkTheme ? Colors.white : Colors.black
        DialogShell(backgroundColor: surface, radius: 28, insetHorizontal: 16, insetVertical: 24, maxWidth: 328, minWidth: 280) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isId ? "Pilih tanggal" : "Select date")
                        .style(TextStyle.labelLarge.copyWith(color: onSurface))
                    Spacer(minLength: 0)
                    Text(headline)
                        .style(TextStyle(fontSize: 32, fontWeight: .w400, fontFamily: .w400, color: onSurface, letterSpacing: 0, height: 1.25))
                        .lineLimit(1)
                }
                .padding(EdgeInsets(top: 16, leading: 24, bottom: 12, trailing: 12))
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 120)
                FDivider(height: 1, color: onSurface)
                DatePicker(
                    "",
                    selection: $selection,
                    in: firstDate.date...max(firstDate.date, lastDate.date),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    FilterTextButton(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop() }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    FilterTextButton(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: confirm) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets(top: 0, leading: 12, bottom: 8, trailing: 12))
            }
        }
        .environment(\.colorScheme, isDarkTheme ? .dark : .light)
    }
}
