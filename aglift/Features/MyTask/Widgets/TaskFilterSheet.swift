import SwiftUI

func taskSortOrderLabel(_ sort: String, _ order: String) -> String {
    let asc = order == "asc"
    switch sort {
    case "heading": return asc ? L10n.filterOrderAZ : L10n.filterOrderZA
    case "due_date": return asc ? L10n.filterOrderSoonest : L10n.filterOrderLatest
    default: return asc ? L10n.filterSortOldest : L10n.filterSortNewest
    }
}

func showTaskFilterSheet() async {
    await Presenter.showModalBottomSheet(
        isScrollControlled: true,
        backgroundColor: .clear,
        barrierColor: Color.black.withValues(alpha: 0.45),
        topRadius: 0
    ) {
        TaskFilterSheet()
    }
}

private struct TaskFilterSheet: View {
    @Environment(MyTaskViewModel.self) private var provider
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding

    @State private var draft: TaskFilter

    init() {
        _draft = State(initialValue: AppDependencies.shared.myTask.filter)
    }

    private func apply() {
        let newFilter = draft
        let vm = provider
        Task { await vm.applyFilter(newFilter) }
        modal?.pop()
    }

    private func reset() {
        draft = TaskFilter(
            boardColumnSlug: draft.boardColumnSlug,
            search: draft.search,
            scope: draft.scope,
            due: draft.due,
            dueDays: draft.dueDays
        )
    }

    private var sheetActiveCount: Int {
        draft.activeCount -
            (draft.boardColumnSlug != nil ? 1 : 0) -
            (draft.scope != nil || draft.due != nil ? 1 : 0)
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let bgColor = AppGlass.of(colorScheme).fill
        let bottomPad = screenPadding.bottom

        GlassSurface(borderRadius: .vertical(top: 24), fill: AppGlass.of(colorScheme).sheet, blur: 30, elevated: false) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isDark ? Color.white.withValues(alpha: 0.15) : AppColors.grey300)
                    .frame(width: 40, height: 4)
                    .padding(.top, 12)

                HStack(spacing: 0) {
                    Text(L10n.filterTitle)
                        .style(TextStyle(
                            fontSize: AppFontSize.heading,
                            fontWeight: .w700,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                    Spacer(minLength: 0)
                    if sheetActiveCount > 0 {
                        Text(L10n.filterActiveCount(sheetActiveCount))
                            .style(TextStyle(
                                fontSize: AppFontSize.small,
                                fontWeight: .w600,
                                color: AppGlass.of(colorScheme).chipInk(AppColors.primary)
                            ))
                            .padding(.symmetric(horizontal: 8 + 1, vertical: 4 + 1))
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(AppColors.primary.withValues(alpha: 0.12))
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1)
                                }
                            )
                            .padding(.trailing, 8)
                    }
                    TextButtonView(onPressed: { reset() }) {
                        Text(L10n.filterReset)
                            .style(TextStyle(fontWeight: .w600, color: AppGlass.of(colorScheme).sheetAccentInk(AppColors.error)))
                            .frame(minWidth: 40)
                    }
                    .frame(minHeight: 48)
                }
                .padding(.fromLTRB(20, 16, 16, 4))

                FDivider(height: 1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        PrioritySection(
                            draft: draft,
                            isDark: isDark,
                            onChange: { draft = $0 }
                        )
                        sectionDivider(isDark)
                        DateRangeSection(
                            draft: draft,
                            isDark: isDark,
                            onChange: { draft = $0 }
                        )
                        sectionDivider(isDark)
                        SortSection(
                            draft: draft,
                            isDark: isDark,
                            onChange: { draft = $0 }
                        )
                        sectionDivider(isDark)
                        CategorySection(
                            draft: draft,
                            isDark: isDark,
                            categories: provider.categories,
                            isLoading: provider.isLoadingCategories,
                            onChange: { draft = $0 }
                        )
                        Spacer().frame(height: 16)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.fromLTRB(20, 16, 20, 8))
                }
                .frame(maxHeight: .infinity)

                ElevatedButtonView(
                    backgroundColor: AppColors.primary,
                    foregroundColor: .white,
                    minHeight: 48,
                    radius: 14,
                    padding: .symmetric(vertical: 14),
                    fullWidth: true,
                    elevation: 0,
                    onPressed: { apply() }
                ) {
                    Text(L10n.filterApply)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
                }
                .padding(.fromLTRB(20, 12 + 1, 20, bottomPad + 16))
                .frame(maxWidth: .infinity)
                .background(bgColor)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(AppGlass.of(colorScheme).sep)
                        .frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: screenSize.height * 0.88)
        }
        .task {
            await provider.fetchCategories()
        }
        .modifier(SheetTapAbsorber(height: screenSize.height))
    }

    private func sectionDivider(_ isDark: Bool) -> some View {
        FDivider(
            height: 1,
            color: AppGlass.of(isDark ? .dark : .light).sep
        )
        .padding(.vertical, 16)
    }
}

private struct SectionTitle: View {
    let title: String
    let isDark: Bool

    var body: some View {
        Text(title)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: .w700,
                color: isDark ? Colors.white70 : AppColors.textSecondary,
                letterSpacing: 0.3
            ))
            .padding(.bottom, 10)
    }
}

private struct PrioritySection: View {
    let draft: TaskFilter
    let isDark: Bool
    let onChange: (TaskFilter) -> Void

    private static let priorities = ["low", "medium", "high"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: L10n.filterPriority, isDark: isDark)
            Wrap(spacing: 8, runSpacing: 8) {
                PriorityChip(
                    label: L10n.filterAll,
                    color: AppColors.primary,
                    isActive: draft.priority == nil,
                    isDark: isDark,
                    onTap: { onChange(draft.copyWith(priority: .some(nil))) },
                    dotColor: false
                )
                ForEach(PrioritySection.priorities, id: \.self) { p in
                    let color = PriorityUtils.colorOf(p)
                    PriorityChip(
                        label: PriorityUtils.labelOf(p),
                        color: color,
                        isActive: draft.priority == p,
                        isDark: isDark,
                        onTap: { onChange(draft.copyWith(priority: p)) }
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PriorityChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color
    let isActive: Bool
    let isDark: Bool
    let onTap: () -> Void
    var dotColor: Bool = true

    var body: some View {
        let fill = isActive
            ? color.withValues(alpha: isDark ? 0.22 : 0.12)
            : isDark
                ? Color.white.withValues(alpha: 0.04)
                : AppColors.grey100
        let border = isActive ? color.withValues(alpha: 0.5) : Color.clear

        HStack(spacing: 0) {
            if dotColor {
                Circle()
                    .fill(isActive ? color : color.withValues(alpha: 0.8))
                    .frame(width: 7, height: 7)
                Spacer().frame(width: 6)
            }
            Text(label)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: isActive ? .w700 : .w500,
                    color: isActive ? AppGlass.of(colorScheme).chipInk(color) : AppGlass.of(colorScheme).ink2
                ))
        }
        .padding(.symmetric(horizontal: 14 + 1.5, vertical: 8 + 1.5))
        .animation(.linear(duration: 0.18)) { content in
            content.background(
                ZStack {
                    RoundedRectangle(cornerRadius: 20).fill(fill)
                    RoundedRectangle(cornerRadius: 20).strokeBorder(border, lineWidth: 1.5)
                }
            )
        }
        .contentShape(RoundedRectangle(cornerRadius: 20))
        .pressable(haptic: .selection) { onTap() }
    }
}

private struct DateRangeSection: View {
    let draft: TaskFilter
    let isDark: Bool
    let onChange: (TaskFilter) -> Void

    private static var fmt: DateFormat { DateFormat("d MMM yyyy", AppDateFormatter.localeTag) }
    private static let paramFmt = DateFormat("yyyy-MM-dd")

    private func pick(_ isFrom: Bool) async {
        let now = DateTime.now()
        let fromDate = draft.from != nil ? DateTime.tryParse(draft.from!) : nil
        let toDate = draft.to != nil ? DateTime.tryParse(draft.to!) : nil

        let initial = isFrom ? (fromDate ?? now) : (toDate ?? now)
        let firstDate = isFrom ? DateTime(now.year - 2) : (fromDate ?? DateTime(now.year - 2))

        let picked = await showFilterDatePicker(
            initialDate: initial.isBefore(firstDate) ? firstDate : initial,
            firstDate: firstDate,
            lastDate: DateTime(now.year + 5)
        )

        guard let picked else { return }
        let str = DateRangeSection.paramFmt.format(picked)

        if isFrom {
            let newTo = (toDate != nil && picked.isAfter(toDate!)) ? nil : draft.to
            onChange(draft.copyWith(from: str, to: .some(newTo)))
        } else {
            onChange(draft.copyWith(to: str))
        }
    }

    var body: some View {
        let fromDate = draft.from != nil ? DateTime.tryParse(draft.from!) : nil
        let toDate = draft.to != nil ? DateTime.tryParse(draft.to!) : nil
        let hasRange = fromDate != nil || toDate != nil

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SectionTitle(title: L10n.filterDeadlineRange, isDark: isDark)
                Spacer(minLength: 0)
                if hasRange {
                    Text(L10n.delete)
                        .style(TextStyle(
                            fontSize: AppFontSize.small,
                            fontWeight: .w600,
                            color: AppGlass.of(isDark ? .dark : .light).sheetAccentInk(AppColors.error)
                        ))
                        .contentShape(Rectangle())
                        .pressable { onChange(draft.copyWith(from: .some(nil), to: .some(nil))) }
                }
            }
            HStack(spacing: 0) {
                DateTile(
                    label: L10n.filterFrom,
                    value: fromDate != nil ? DateRangeSection.fmt.format(fromDate!) : nil,
                    isDark: isDark,
                    onTap: { Task { await pick(true) } }
                )
                .frame(maxWidth: .infinity)
                Icon(Icons.arrow_forward_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)
                    .padding(.horizontal, 10)
                DateTile(
                    label: L10n.filterTo,
                    value: toDate != nil ? DateRangeSection.fmt.format(toDate!) : nil,
                    isDark: isDark,
                    onTap: { Task { await pick(false) } }
                )
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        #if DEBUG
        .onAppear {
            if DebugLaunch.consume("AGLIFT_FILTER_DATE") == "range" {
                let now = DateTime.now()
                onChange(draft.copyWith(from: DateRangeSection.paramFmt.format(now.subtract(Duration(days: 7))), to: DateRangeSection.paramFmt.format(now)))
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
        let fill = hasValue
            ? AppColors.primary.withValues(alpha: isDark ? 0.15 : 0.07)
            : isDark
                ? Color.white.withValues(alpha: 0.04)
                : AppColors.grey100
        let border = hasValue ? AppColors.primary.withValues(alpha: 0.35) : Color.clear

        HStack(spacing: 0) {
            Icon(
                Icons.calendar_today_rounded,
                size: 14,
                color: hasValue ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2
            )
            Spacer().frame(width: 6)
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w600,
                        color: hasValue ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2
                    ))
                Spacer().frame(height: 2)
                Text(value ?? L10n.filterPickDate)
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        fontWeight: hasValue ? .w600 : .w400,
                        color: hasValue
                            ? (isDark ? .white : AppColors.textPrimary)
                            : AppGlass.of(isDark ? .dark : .light).ink2
                    ))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.all(12 + 1.5))
        .animation(.linear(duration: 0.18)) { content in
            content.background(
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(fill)
                    RoundedRectangle(cornerRadius: 12).strokeBorder(border, lineWidth: 1.5)
                }
            )
        }
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .pressable { onTap() }
    }
}

private struct SortSection: View {
    @Environment(\.colorScheme) private var colorScheme
    let draft: TaskFilter
    let isDark: Bool
    let onChange: (TaskFilter) -> Void

    var body: some View {
        let sortOptions: [(String, String)] = [
            ("created_at", L10n.filterSortCreatedAt),
            ("due_date", L10n.filterSortDueDate),
            ("heading", L10n.filterSortTitle),
        ]

        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: L10n.filterSort, isDark: isDark)

            Wrap(spacing: 8, runSpacing: 8) {
                ForEach(Array(sortOptions.enumerated()), id: \.offset) { _, opt in
                    let (value, label) = opt
                    let isActive = draft.sort == value
                    let fill = isActive
                        ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
                        : isDark
                            ? Color.white.withValues(alpha: 0.04)
                            : AppColors.grey100
                    let border = isActive ? AppColors.primary.withValues(alpha: 0.5) : Color.clear
                    Text(label)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: isActive ? .w700 : .w500,
                            color: isActive ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2
                        ))
                        .padding(.symmetric(horizontal: 14 + 1.5, vertical: 8 + 1.5))
                        .animation(.linear(duration: 0.18)) { content in
                            content.background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 20).fill(fill)
                                    RoundedRectangle(cornerRadius: 20).strokeBorder(border, lineWidth: 1.5)
                                }
                            )
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 20))
                        .pressable(haptic: .selection) {
                            onChange(value == "heading" && draft.sort != "heading"
                                ? draft.copyWith(sort: value, order: "asc")
                                : draft.copyWith(sort: value))
                        }
                }
            }

            Spacer().frame(height: 12)

            HStack(spacing: 0) {
                OrderBtn(
                    label: taskSortOrderLabel(draft.sort, "desc"),
                    icon: Icons.arrow_downward_rounded,
                    isActive: draft.order == "desc",
                    isDark: isDark,
                    onTap: { onChange(draft.copyWith(order: "desc")) }
                )
                Spacer().frame(width: 10)
                OrderBtn(
                    label: taskSortOrderLabel(draft.sort, "asc"),
                    icon: Icons.arrow_upward_rounded,
                    isActive: draft.order == "asc",
                    isDark: isDark,
                    onTap: { onChange(draft.copyWith(order: "asc")) }
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        let fill = isActive
            ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
            : isDark
                ? Color.white.withValues(alpha: 0.04)
                : AppColors.grey100
        let border = isActive ? AppColors.primary.withValues(alpha: 0.5) : Color.clear

        HStack(spacing: 0) {
            Icon(
                icon,
                size: 14,
                color: isActive ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2
            )
            Spacer().frame(width: 6)
            Text(label)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: isActive ? .w700 : .w500,
                    color: isActive ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2
                ))
        }
        .frame(maxWidth: .infinity)
        .padding(.symmetric(horizontal: 1.5, vertical: 10 + 1.5))
        .animation(.linear(duration: 0.18)) { content in
            content.background(
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(fill)
                    RoundedRectangle(cornerRadius: 10).strokeBorder(border, lineWidth: 1.5)
                }
            )
        }
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .pressable(haptic: .selection) { onTap() }
    }
}

private struct CategorySection: View {
    let draft: TaskFilter
    let isDark: Bool
    let categories: [TaskCategoryModel]
    let isLoading: Bool
    let onChange: (TaskFilter) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SectionTitle(title: L10n.filterCategory, isDark: isDark)
                if isLoading {
                    Spacer().frame(width: 8)
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 12)
                }
            }
            if categories.isEmpty && !isLoading {
                Text(L10n.editTaskCategoryNone)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
            } else {
                Wrap(spacing: 8, runSpacing: 8) {
                    CategoryChip(
                        label: L10n.filterAll,
                        isActive: draft.categoryId == nil,
                        isDark: isDark
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 20))
                    .pressable(haptic: .selection) { onChange(draft.copyWith(categoryId: .some(nil))) }
                    ForEach(Array(categories.enumerated()), id: \.offset) { _, cat in
                        CategoryChip(
                            label: cat.name,
                            isActive: draft.categoryId == cat.id,
                            isDark: isDark
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 20))
                        .pressable(haptic: .selection) { onChange(draft.copyWith(categoryId: cat.id)) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CategoryChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let isActive: Bool
    let isDark: Bool

    var body: some View {
        let teal = AppColors.teal
        let fill = isActive
            ? teal.withValues(alpha: isDark ? 0.22 : 0.1)
            : isDark
                ? Color.white.withValues(alpha: 0.04)
                : AppColors.grey100
        let border = isActive ? teal.withValues(alpha: 0.5) : Color.clear

        Text(label)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: isActive ? .w700 : .w500,
                color: isActive ? AppGlass.of(colorScheme).chipInk(teal) : AppGlass.of(colorScheme).ink2
            ))
            .padding(.symmetric(horizontal: 14 + 1.5, vertical: 8 + 1.5))
            .animation(.linear(duration: 0.18)) { content in
                content.background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 20).fill(fill)
                        RoundedRectangle(cornerRadius: 20).strokeBorder(border, lineWidth: 1.5)
                    }
                )
            }
    }
}

private func showFilterDatePicker(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) async -> DateTime? {
    let result = await Presenter.showDialog {
        FilterDatePickerDialog(initialDate: initialDate, firstDate: firstDate, lastDate: lastDate)
    }
    return result as? DateTime
}

private struct FilterDatePickerDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme

    private let firstDate: DateTime
    private let lastDate: DateTime
    @State private var selection: Date

    init(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) {
        let first = DateTime(firstDate.year, firstDate.month, firstDate.day)
        let last = DateTime(lastDate.year, lastDate.month, lastDate.day)
        let initial = DateTime(initialDate.year, initialDate.month, initialDate.day)
        self.firstDate = first
        self.lastDate = last
        _selection = State(initialValue: min(max(initial.date, first.date), last.date))
    }

    private var isEn: Bool { L10n.languageCode == "en" }

    private var headline: String {
        let d = DateTime(date: selection)
        return isEn
            ? DateFormat("EEE, MMM d", "en_US").format(d)
            : DateFormat("EEE, d MMM", "id_ID").format(d)
    }

    var body: some View {
        let isDarkTheme = colorScheme == .dark
        let surface = isDarkTheme ? Color(hex: 0xFF121212) : Colors.white
        let onSurface = isDarkTheme ? Colors.white : Colors.black
        DialogShell(
            backgroundColor: surface,
            radius: 28,
            insetHorizontal: 16,
            insetVertical: 24,
            maxWidth: 360,
            minWidth: 280
        ) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 16)
                    Text(isEn ? "Select date" : "Pilih tanggal")
                        .style(TextStyle.labelLarge.copyWith(color: onSurface))
                    Spacer(minLength: 0)
                    Text(headline)
                        .style(TextStyle(
                            fontSize: 32,
                            fontWeight: .w400,
                            fontFamily: .w400,
                            color: onSurface,
                            letterSpacing: 0,
                            height: 1.25
                        ))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                }
                .padding(.only(left: 24, right: 12, bottom: 12))
                .frame(height: 120)

                FDivider(height: 1, color: onSurface)

                DatePicker(
                    "",
                    selection: $selection,
                    in: firstDate.date...lastDate.date,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                .padding(.horizontal, 12)

                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop() }) {
                        Text(isEn ? "Cancel" : "Batal").style(nil)
                    }
                    .frame(minHeight: 48)
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: {
                        let picked = DateTime(date: selection)
                        modal?.pop(DateTime(picked.year, picked.month, picked.day))
                    }) {
                        Text(isEn ? "OK" : "Oke").style(nil)
                    }
                    .frame(minHeight: 48)
                }
                .padding(.horizontal, 8)
                .frame(minHeight: 52)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .environment(\.colorScheme, isDarkTheme ? .dark : .light)
    }
}
