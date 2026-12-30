import SwiftUI

struct MyTaskScreen: View {
    @Environment(MyTaskViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom

    @State private var searchText = ""
    @State private var debounce = MyTaskDebounce()
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @State private var scroll = MyTaskScrollState()
    @State private var didInit = false

    let initialFilter: TaskFilter?

    init(initialFilter: TaskFilter? = nil) {
        self.initialFilter = initialFilter
    }

    var body: some View {
        let isDark = colorScheme == .dark
        Scaffold(backgroundColor: Colors.transparent) {
            ZStack(alignment: .topLeading) {
                CenteredRefreshIndicator(showSpinner: false, onRefresh: {
                    await Task { await provider.fetchTasks() }.value
                }) {
                    scrollView(isDark: isDark)
                }
                // Tombol + mengambang dihapus (20 Nov 2026): tombol + di navbar sudah
                // membuka menu yang pilihan pertamanya "Tugas".
                MyTaskScrollToTop(scroll: scroll, bottom: safeBottom + 80) {
                    withAnimation(.flutterEaseOut(0.4)) {
                        scrollPosition.scrollTo(edge: .top)
                    }
                }
            }
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .onAppear {
            if !didInit {
                didInit = true
                searchText = ""
                if let initialFilter {
                    Task { await provider.applyFilter(initialFilter) }
                } else {
                    Task { await provider.clearFilter() }
                }
            }
        }
    }

    private func onScroll(_ m: MyTaskScrollMetrics) {
        if m.pixels >= m.maxScrollExtent - 200 {
            Task { await provider.fetchTasks(refresh: false) }
        }
    }

    private func onSearchChanged(_ value: String) {
        debounce.task?.cancel()
        debounce.task = Task {
            try? await Task.sleep(for: .milliseconds(500))
            if Task.isCancelled { return }
            let search: String? = value.isEmpty ? nil : value
            let newFilter = provider.filter.copyWith(search: .some(search))
            Task { await provider.applyFilter(newFilter) }
        }
    }

    private func clearAll() {
        debounce.task?.cancel()
        searchText = ""
        Task { await provider.clearFilter() }
    }

    private func clearSearch() {
        debounce.task?.cancel()
        searchText = ""
        if provider.filter.search != nil {
            let newFilter = provider.filter.copyWith(search: .some(nil))
            Task { await provider.applyFilter(newFilter) }
        }
    }

    private func openDetail(_ task: TaskModel) {
        Task {
            _ = await AppRouter.shared.pushForResult(TaskDetailScreen(taskId: task.id, initialTask: task))
            await provider.fetchTasks(silent: true)
        }
    }

    private func openFilterSheet() {
        Task { await showTaskFilterSheet() }
    }

    private func openCreateTask() {
        AppRouter.shared.push(TaskFormScreen())
    }

    private func groupTasks(_ tasks: [TaskModel]) -> [(String, [TaskModel])] {
        let now = DateTime.now()
        let todayStart = DateTime(now.year, now.month, now.day)
        let in7Days = todayStart.add(Duration(days: 7))

        var overdue: [TaskModel] = []
        var today: [TaskModel] = []
        var thisWeek: [TaskModel] = []
        var upcoming: [TaskModel] = []
        var noDeadline: [TaskModel] = []

        for task in tasks {
            if task.isCompleted { continue }
            if task.isOverdue {
                overdue.append(task)
            } else if task.isDueToday {
                today.append(task)
            } else {
                let due = task.dueDateTime
                if due == nil {
                    noDeadline.append(task)
                } else {
                    let dueDay = DateTime(due!.year, due!.month, due!.day)
                    if !dueDay.isAfter(in7Days) {
                        thisWeek.append(task)
                    } else {
                        upcoming.append(task)
                    }
                }
            }
        }

        var result: [(String, [TaskModel])] = []
        if !overdue.isEmpty { result.append(("overdue", overdue)) }
        if !today.isEmpty { result.append(("today", today)) }
        if !thisWeek.isEmpty { result.append(("this_week", thisWeek)) }
        if !upcoming.isEmpty { result.append(("upcoming", upcoming)) }
        if !noDeadline.isEmpty { result.append(("no_deadline", noDeadline)) }
        return result
    }

    private func sectionColor(_ key: String) -> Color {
        switch key {
        case "overdue": return AppColors.error
        case "today": return Color(hex: 0xFFF57C00)
        case "this_week": return AppColors.primary
        case "upcoming": return AppColors.info
        case "completed": return AppColors.success
        default: return AppGlass.of(colorScheme).ink2
        }
    }

    private func sectionTitle(_ key: String) -> String {
        switch key {
        case "overdue": return L10n.sectionOverdue
        case "today": return L10n.sectionToday
        case "this_week": return L10n.sectionThisWeek
        case "upcoming": return L10n.sectionUpcoming
        case "no_deadline": return L10n.sectionNoDeadline
        default: return key
        }
    }

    private var taskCountBySlug: [String?: Int] {
        if provider.isLoading || provider.error != nil {
            return [:]
        }
        let slug = provider.filter.boardColumnSlug
        var counts: [String?: Int] = [slug: provider.total]
        if slug == nil && !provider.hasMore {
            for t in provider.tasks {
                if let s = t.boardColumnSlug {
                    counts[s] = (counts[s] ?? 0) + 1
                }
            }
        }
        return counts
    }

    private var toolbarFilterCount: Int {
        provider.filter.activeCount - (provider.filter.boardColumnSlug != nil ? 1 : 0)
    }

    private func scrollView(isDark: Bool) -> some View {
        let scroll = scroll
        return ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    TitleSection(isDark: isDark)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { scroll.titleHeight = $0 }

                    MyTaskPinnedHeader(scroll: scroll) { shrinkOffset in
                        StickyToolbar(
                            isDark: isDark,
                            searchText: $searchText,
                            onSearchChanged: onSearchChanged,
                            onSearchClear: clearSearch,
                            onFilterTap: openFilterSheet,
                            filterCount: toolbarFilterCount,
                            hasActiveFilter: toolbarFilterCount > 0,
                            onClearFilter: clearAll,
                            selectedBoardColumnSlug: provider.filter.boardColumnSlug,
                            onSelectBoardColumn: { slug in
                                let f = provider.filter.copyWith(boardColumnSlug: .some(slug))
                                Task { await provider.applyFilter(f) }
                            },
                            boardColumns: provider.boardColumns,
                            taskCountBySlug: taskCountBySlug,
                            shrinkOffset: shrinkOffset
                        )
                    }
                    .frame(height: StickyToolbar.maxExtent, alignment: .top)
                    .visualEffect { content, proxy in
                        content.offset(y: max(0, -proxy.frame(in: .scrollView).minY))
                    }
                    .zIndex(1)

                    ActiveFilterPills(
                        filter: provider.filter,
                        categories: provider.categories,
                        isDark: isDark,
                        onRemove: { updated in Task { await provider.applyFilter(updated) } }
                    )

                    Spacer().frame(height: 4)
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { scroll.topHeight = $0 }
                .zIndex(1)

                content(isDark: isDark)
            }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.never)
        .scrollPosition($scrollPosition)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { scroll.viewportHeight = $0 }
        .onScrollGeometryChange(for: MyTaskScrollMetrics.self) { geometry in
            MyTaskScrollMetrics(
                pixels: geometry.contentOffset.y + geometry.contentInsets.top,
                maxScrollExtent: max(
                    0,
                    geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height
                )
            )
        } action: { old, new in
            scroll.pixels = new.pixels
            scroll.maxScrollExtent = new.maxScrollExtent
            if old.pixels != new.pixels {
                onScroll(new)
            }
        }
    }

    @ViewBuilder
    private func content(isDark: Bool) -> some View {
        if provider.isLoading {
            SkeletonShimmer {
                VStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { _ in
                        TaskCardSkeleton(isDark: isDark)
                            .padding(.bottom, 10)
                    }
                }
                .padding(EdgeInsets.fromLTRB(16, 8, 16, 0))
            }
        } else if let error = provider.error {
            fillRemaining {
                ErrorState(message: error, onRetry: { Task { await provider.fetchTasks() } })
            }
        } else if provider.tasks.isEmpty {
            fillRemaining {
                EmptyState(
                    hasFilter: provider.filter.hasActiveFilter,
                    onClear: clearAll,
                    onCreateTask: openCreateTask
                )
            }
        } else {
            buildTaskList(isDark: isDark)

            Group {
                if provider.isLoadingMore {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2)
                        .frame(maxWidth: .infinity)
                } else if provider.hasMore {
                    Color.clear.frame(width: 0, height: 0)
                } else {
                    Text(L10n.tasksDisplayed(provider.total))
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)

            Spacer().frame(height: safeBottom + 80)
        }
    }

    private func fillRemaining<V: View>(@ViewBuilder _ child: @escaping () -> V) -> some View {
        MyTaskFillRemaining(scroll: scroll, child: child)
    }

    private func buildTaskList(isDark: Bool) -> some View {
        let tasks = provider.tasks
        let twoCol = min(screenSize.width, screenSize.height) >= 600 || screenSize.width > screenSize.height

        let groups = groupTasks(tasks)
        let completed = tasks.filter { $0.isCompleted }

        var rows: [TaskListRow] = []

        for (key, value) in groups {
            rows.append(.header(title: sectionTitle(key), count: value.count, color: sectionColor(key)))
            addTaskRows(value, twoCol, &rows)
        }

        if !completed.isEmpty {
            rows.append(.header(title: L10n.sectionCompleted, count: completed.count, color: AppColors.success))
            addTaskRows(completed, twoCol, &rows)
        }

        return LazyVStack(spacing: 0) {
            ForEach(rows) { row in
                rowView(row, isDark: isDark)
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 0, 16, 0))
    }

    private func addTaskRows(_ tasks: [TaskModel], _ twoCol: Bool, _ out: inout [TaskListRow]) {
        if twoCol {
            var i = 0
            while i < tasks.count {
                let left = tasks[i]
                let right: TaskModel? = i + 1 < tasks.count ? tasks[i + 1] : nil
                out.append(.pair(left, right))
                i += 2
            }
        } else {
            for task in tasks {
                out.append(.single(task))
            }
        }
    }

    @ViewBuilder
    private func rowView(_ row: TaskListRow, isDark: Bool) -> some View {
        switch row {
        case let .header(title, count, color):
            SectionHeader(title: title, count: count, color: color)
        case let .single(task):
            TaskCard(task: task, isDark: isDark, onTap: { openDetail(task) })
                .padding(.bottom, 10)
        case let .pair(left, right):
            HStack(alignment: .top, spacing: 0) {
                TaskCard(task: left, isDark: isDark, onTap: { openDetail(left) })
                    .frame(maxWidth: .infinity)
                Spacer().frame(width: 10)
                Group {
                    if let right {
                        TaskCard(task: right, isDark: isDark, onTap: { openDetail(right) })
                    } else {
                        Color.clear.frame(height: 0)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, 10)
        }
    }
}

private final class MyTaskDebounce {
    var task: Task<Void, Never>?

    deinit {
        task?.cancel()
    }
}

@Observable
private final class MyTaskScrollState {
    var pixels: CGFloat = 0
    var maxScrollExtent: CGFloat = 0
    var titleHeight: CGFloat = 0
    var topHeight: CGFloat = 0
    var viewportHeight: CGFloat = 0
}

private struct MyTaskScrollToTop: View {
    let scroll: MyTaskScrollState
    let bottom: CGFloat
    let onTap: () -> Void

    var body: some View {
        ScrollToTopButton(offset: scroll.pixels, bottom: bottom, onTap: onTap)
    }
}

private struct MyTaskPinnedHeader<Content: View>: View {
    let scroll: MyTaskScrollState
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        content(min(max(0, scroll.pixels - scroll.titleHeight), StickyToolbar.maxExtent))
    }
}

private struct MyTaskFillRemaining<Child: View>: View {
    let scroll: MyTaskScrollState
    @ViewBuilder let child: () -> Child

    var body: some View {
        let extent = max(0, scroll.viewportHeight - scroll.topHeight + min(scroll.pixels, scroll.topHeight))
        child()
            .frame(maxWidth: .infinity)
            .frame(height: extent)
            .frame(height: scroll.viewportHeight, alignment: .top)
    }
}

private struct MyTaskScrollMetrics: Equatable {
    var pixels: CGFloat
    var maxScrollExtent: CGFloat
}

private enum TaskListRow: Identifiable {
    case header(title: String, count: Int, color: Color)
    case single(TaskModel)
    case pair(TaskModel, TaskModel?)

    var id: String {
        switch self {
        case let .header(title, _, _): return "header_\(title)"
        case let .single(task): return "\(task.id)"
        case let .pair(left, right): return "\(left.id)_\(right.map { String($0.id) } ?? "null")"
        }
    }
}

private struct SectionHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let count: Int
    let color: Color

    var body: some View {
        HStack(spacing: 0) {
            Text(title.uppercased())
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(colorScheme).sheetAccentInk(color), letterSpacing: 0.8))
            Spacer().frame(width: 8)
            Text("\(count)")
                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).sheetChipInk(color)))
                .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 1))
                .background(RoundedRectangle(cornerRadius: 20).fill(color.withValues(alpha: colorScheme == .dark ? 0.12 : 0.08)))
            Spacer().frame(width: 10)
            FDivider(
                height: 1,
                thickness: 1,
                color: AppGlass.of(colorScheme).sep
            )
            .frame(maxWidth: .infinity)
        }
        .padding(EdgeInsets.fromLTRB(0, 8, 0, 10))
    }
}

private struct TitleSection: View {
    @Environment(MyTaskViewModel.self) private var provider
    let isDark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L10n.myTask)
                .style(TextStyle(
                    fontSize: AppFontSize.display,
                    fontWeight: .w700,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
            if provider.total > 0 {
                Spacer().frame(height: 2)
                Text(L10n.tasksFound(provider.total))
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets.fromLTRB(16, 16, 16, 8))
    }
}

private struct SqBtn: View {
    let icon: IconData
    let size: CGFloat
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        let glass = AppGlass.of(isDark ? .dark : .light)
        Icon(icon, size: size * 0.50, color: glass.ink2)
            .frame(width: size, height: size)
            .background(shape.fill(glass.fill))
            .overlay(shape.strokeBorder(
                glass.sep,
                lineWidth: 1
            ))
            .contentShape(Rectangle())
            .pressable { onTap() }
    }
}

private struct FilterBtn: View {
    let count: Int
    let size: CGFloat
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        let glass = AppGlass.of(isDark ? .dark : .light)
        ZStack(alignment: .topTrailing) {
            Icon(
                Icons.tune_rounded,
                size: size * 0.52,
                color: count > 0 ? glass.chipInk(AppColors.primary) : glass.ink2
            )
            .frame(width: size, height: size)
            .background(shape.fill(
                count > 0
                    ? AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1)
                    : glass.fill
            ))
            .overlay(shape.strokeBorder(
                count > 0
                    ? AppColors.primary.withValues(alpha: 0.4)
                    : glass.sep,
                lineWidth: 1
            ))
            if count > 0 {
                Text("\(count)")
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w800, color: Colors.white))
                    .frame(width: 17, height: 17)
                    .background(Circle().fill(AppColors.primary))
                    .offset(x: 5, y: -5)
            }
        }
        .contentShape(Rectangle())
        .pressable { onTap() }
    }
}

private struct ActiveFilterPills: View {
    let filter: TaskFilter
    let categories: [TaskCategoryModel]
    let isDark: Bool
    let onRemove: (TaskFilter) -> Void

    var body: some View {
        var pills: [(String, () -> Void)] = []

        if filter.priority != nil {
            let p = filter.priority!
            pills.append((
                L10n.filterPriorityActive(PriorityUtils.labelOf(p)),
                { onRemove(filter.copyWith(priority: .some(nil))) }
            ))
        }
        if filter.from != nil || filter.to != nil {
            func short(_ ymd: String) -> String {
                guard let d = DateTime.tryParse(ymd) else { return ymd }
                return DateFormat("d MMM", AppDateFormatter.localeTag).format(d)
            }
            var parts: [String] = []
            if let from = filter.from {
                parts.append(L10n.filterFromDate(short(from)))
            }
            if let to = filter.to {
                parts.append(L10n.filterToDate(short(to)))
            }
            let label = parts.joined(separator: " ")
            pills.append((label, { onRemove(filter.copyWith(from: .some(nil), to: .some(nil))) }))
        }
        if filter.categoryId != nil {
            let categoryName = categories.first { $0.id == filter.categoryId }?.name
            pills.append((
                categoryName ?? L10n.filterCategoryId(filter.categoryId!),
                { onRemove(filter.copyWith(categoryId: .some(nil))) }
            ))
        }
        if filter.scope != nil || filter.due != nil {
            let label: String
            switch filter.due {
            case "today": label = L10n.dashboardTodayTasks
            case "upcoming": label = filter.dueDays != nil ? L10n.dashboardDeadlineWeek : L10n.dashboardDeadlineSoon
            case "overdue": label = L10n.sectionOverdue
            default: label = L10n.myTask
            }
            pills.append((
                label,
                { onRemove(filter.copyWith(scope: .some(nil), due: .some(nil), dueDays: .some(nil))) }
            ))
        }
        if filter.sort != "created_at" || filter.order != "desc" {
            let sortLabel: String
            switch filter.sort {
            case "due_date": sortLabel = L10n.filterSortDueDate
            case "heading": sortLabel = L10n.filterSortTitle
            default: sortLabel = L10n.filterSortCreatedAt
            }
            pills.append((
                L10n.filterSortPill(sortLabel, taskSortOrderLabel(filter.sort, filter.order)),
                { onRemove(filter.copyWith(sort: "created_at", order: "desc")) }
            ))
        }

        return Group {
            if pills.isEmpty {
                EmptyView()
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Array(pills.enumerated()), id: \.offset) { _, pill in
                            pillView(label: pill.0, onTap: pill.1)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(maxHeight: .infinity)
                }
                .scrollIndicators(.hidden)
                .frame(height: 32)
                .padding(.top, 8)
            }
        }
    }

    private func pillView(label: String, onTap: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        return HStack(spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)))
                .fixedSize()
            Spacer().frame(width: 4)
            Icon(Icons.close_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
        }
        .padding(.horizontal, 10 + 1)
        .frame(maxHeight: .infinity)
        .background(shape.fill(AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08)))
        .overlay(shape.strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1))
        .contentShape(Rectangle())
        .pressable { onTap() }
    }
}

private struct StatusFilter: View {
    let selected: String?
    let onSelect: (String?) -> Void
    let isDark: Bool
    let boardColumns: [BoardColumnModel]
    let taskCountBySlug: [String?: Int]
    var compactFactor: CGFloat = 0.0

    @State private var scrollPosition = ScrollPosition(edge: .leading)

    var body: some View {
        // Label cip kolom: badan (14) saat lapang, mengecil ke keterangan (11) saat kepala dipadatkan.
        let fontSize = AppFontSize.body - ((AppFontSize.body - AppFontSize.caption) * compactFactor)
        let iconSize = 14.0 - (2.0 * compactFactor)
        let hPad = 14.0 - (4.0 * compactFactor)

        var items: [(String?, String, Color)] = [(nil, L10n.all, AppColors.primary)]
        items.append(contentsOf: boardColumns.map { c in
            (c.slug as String?, PriorityUtils.columnLabel(c.name), PriorityUtils.statusColorOf(c.slug))
        })

        return ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    chip(
                        index: i,
                        value: item.0,
                        label: item.1,
                        color: item.2,
                        fontSize: fontSize,
                        iconSize: iconSize,
                        hPad: hPad
                    )
                }
            }
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scrollPosition)
        .onChange(of: selected) { old, new in
            if new == nil && old != nil {
                withAnimation(.flutterEaseOut(0.3)) {
                    scrollPosition.scrollTo(edge: .leading)
                }
            }
        }
    }

    private func chip(
        index i: Int,
        value: String?,
        label: String,
        color: Color,
        fontSize: CGFloat,
        iconSize: CGFloat,
        hPad: CGFloat
    ) -> some View {
        let isActive = selected == value
        let activeColor = i == 0 ? AppColors.primary : color
        let shape = RoundedRectangle(cornerRadius: 22)
        let count = taskCountBySlug[value]

        return HStack(spacing: 0) {
            if i == 0 {
                Icon(
                    Icons.apps_rounded,
                    size: iconSize,
                    color: isActive ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2
                )
            } else {
                Circle()
                    .fill(isActive ? Colors.white : color.withValues(alpha: 0.8))
                    .frame(width: iconSize * 0.7, height: iconSize * 0.7)
            }
            Spacer().frame(width: 6)
            Text(label)
                .style(TextStyle(
                    fontSize: fontSize,
                    fontWeight: .w600,
                    color: isActive ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2
                ))
                .fixedSize()
            if let count {
                Spacer().frame(width: 4)
                Text("\(count)")
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w700,
                        color: isActive ? Colors.white : activeColor
                    ))
                    .fixedSize()
                    .padding(EdgeInsets.symmetric(horizontal: 4, vertical: 1))
                    .background(RoundedRectangle(cornerRadius: 8).fill(
                        isActive ? Color.white.withValues(alpha: 0.25) : activeColor.withValues(alpha: 0.12)
                    ))
            }
        }
        .frame(maxHeight: .infinity)
        .animation(.linear(duration: 0.2)) { content in
            content
                .padding(.horizontal, hPad + 1)
                .background(
                    shape
                        .fill(isActive ? activeColor : AppGlass.of(isDark ? .dark : .light).fill)
                        .boxShadow(
                            color: isActive ? activeColor.withValues(alpha: 0.3) : activeColor.withValues(alpha: 0),
                            blurRadius: isActive ? 8 : 0,
                            offset: isActive ? .offset(0, 3) : .zero
                        )
                )
                .overlay(shape.strokeBorder(
                    isActive
                        ? activeColor
                        : AppGlass.of(isDark ? .dark : .light).sep,
                    lineWidth: 1
                ))
        }
        .contentShape(Rectangle())
        .pressable(haptic: .selection) { onSelect(value) }
    }
}

private struct StickyToolbar: View {
    static let maxExtent: CGFloat = 116.0
    static let minExtent: CGFloat = 92.0

    let isDark: Bool
    @Binding var searchText: String
    let onSearchChanged: (String) -> Void
    let onSearchClear: () -> Void
    let onFilterTap: () -> Void
    let filterCount: Int
    let hasActiveFilter: Bool
    let onClearFilter: () -> Void
    let selectedBoardColumnSlug: String?
    let onSelectBoardColumn: (String?) -> Void
    let boardColumns: [BoardColumnModel]
    let taskCountBySlug: [String?: Int]
    let shrinkOffset: CGFloat

    @FocusState private var searchFocused: Bool

    private func l(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        (a + (b - a) * t).rounded(.down)
    }

    var body: some View {
        let range = Self.maxExtent - Self.minExtent
        let t = range > 0 ? min(max(shrinkOffset / range, 0.0), 1.0) : 0.0
        let pinned = shrinkOffset > 0
        let extent = max(Self.minExtent, Self.maxExtent - shrinkOffset)

        let searchH = l(42.0, 36.0, t)
        let chipH = l(44.0, 36.0, t)
        let topPad = l(12.0, 8.0, t)
        let gap = l(8.0, 6.0, t)

        VStack(spacing: 0) {
            Spacer().frame(height: topPad)

            HStack(spacing: 0) {
                if hasActiveFilter {
                    SqBtn(
                        icon: Icons.filter_list_off_rounded,
                        size: searchH,
                        isDark: isDark,
                        onTap: onClearFilter
                    )
                    Spacer().frame(width: 8)
                }
                searchField(height: searchH)
                    .frame(maxWidth: .infinity)
                Spacer().frame(width: 8)
                FilterBtn(
                    count: filterCount,
                    size: searchH,
                    isDark: isDark,
                    onTap: onFilterTap
                )
            }
            .frame(height: searchH)
            .padding(.horizontal, 16)

            Spacer().frame(height: gap)

            StatusFilter(
                selected: selectedBoardColumnSlug,
                onSelect: onSelectBoardColumn,
                isDark: isDark,
                boardColumns: boardColumns,
                taskCountBySlug: taskCountBySlug,
                compactFactor: t
            )
            .frame(height: chipH)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: extent, alignment: .top)
        .background {
            if pinned {
                GlassBarBackground()
            }
        }
    }

    private func searchField(height: CGFloat) -> some View {
        let scheme = MaterialScheme.of(isDark ? .dark : .light)
        let fieldShape = RoundedRectangle(cornerRadius: 12)
        return GlassSurface(height: height, borderRadius: .circular(10), elevated: false) {
            HStack(spacing: 0) {
                Icon(Icons.search_rounded, size: 18, color: AppGlass.of(isDark ? .dark : .light).ink2)
                    .frame(width: 48)
                InputField(
                    text: $searchText,
                    decoration: InputDecoration(
                        hintText: L10n.searchTask,
                        hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                        filled: false,
                        contentPadding: EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: searchText.isEmpty ? 4 : 0),
                        border: InputBorder.none,
                        isDense: true
                    ),
                    style: TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? Colors.white : AppColors.textPrimary
                    ),
                    focus: $searchFocused,
                    onChanged: onSearchChanged
                )
                .frame(maxWidth: .infinity)
                if !searchText.isEmpty {
                    IconButtonView(
                        icon: Icons.close_rounded,
                        size: 16,
                        color: AppGlass.of(isDark ? .dark : .light).ink2,
                        tooltip: L10n.searchClear,
                        onPressed: onSearchClear
                    )
                    .frame(height: height)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fieldShape.fill(scheme.inputFill))
            .overlay(fieldShape.strokeBorder(
                searchFocused
                    ? (isDark ? AppColors.primaryLight : AppColors.primary)
                    : scheme.inputBorder,
                lineWidth: searchFocused ? 1.5 : 1
            ))
            .contentShape(Rectangle())
            .onTapGesture { searchFocused = true }
        }
    }
}

private struct EmptyState: View {
    @Environment(\.colorScheme) private var colorScheme
    let hasFilter: Bool
    let onClear: () -> Void
    let onCreateTask: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.task_alt_rounded, size: 38, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                .frame(width: 80, height: 80)
                .background(Circle().fill(AppColors.primary.withValues(alpha: 0.08)))
            Spacer().frame(height: 16)
            Text(hasFilter ? L10n.noResultsFound : L10n.noTasksYet)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w600, color: colorScheme == .dark ? Colors.white : AppColors.textPrimary))
            Spacer().frame(height: 6)
            Text(hasFilter ? L10n.noResultsFilterSubtitle : L10n.noTasksYetSubtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2, height: 1.5))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 20)
            if hasFilter {
                TextButtonView(
                    padding: EdgeInsets.fromLTRB(12, 8, 16, 8),
                    onPressed: onClear
                ) {
                    HStack(spacing: 8) {
                        Icon(Icons.filter_list_off_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                        Text(L10n.clearFilter)
                            .style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                    }
                }
                .frame(minHeight: 48)
            } else {
                let shape = RoundedRectangle(cornerRadius: 12)
                HStack(spacing: 0) {
                    Icon(Icons.add_rounded, size: 18, color: Colors.white)
                    Spacer().frame(width: 8)
                    Text(L10n.createNewTask)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: Colors.white))
                }
                .padding(EdgeInsets.symmetric(horizontal: 24, vertical: 12))
                .background(
                    shape
                        .fill(LinearGradient(
                            colors: [AppColors.primaryLight, AppColors.primary],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .boxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: .offset(0, 4)
                        )
                )
                .contentShape(Rectangle())
                .pressable { onCreateTask() }
            }
        }
        .padding(.all(40))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ErrorState: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textDisabled)
            Spacer().frame(height: 16)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 20)
            TextButtonView(
                padding: EdgeInsets.fromLTRB(12, 8, 16, 8),
                onPressed: onRetry
            ) {
                HStack(spacing: 8) {
                    Icon(Icons.refresh_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                    Text(L10n.retry)
                        .style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                }
            }
            .frame(minHeight: 48)
        }
        .padding(.all(32))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct TaskCardSkeleton: View {
    let isDark: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                SkeletonBone(height: 14, width: 14, radius: 7)
                Spacer().frame(width: 8)
                SkeletonBone(height: 13, width: 160)
                Spacer(minLength: 0)
                SkeletonBone(height: 20, width: 52)
            }
            Spacer().frame(height: 10)
            SkeletonBone(height: 13, width: 120)
            Spacer().frame(height: 12)
            HStack(spacing: 0) {
                SkeletonBone(height: 12, width: 80, radius: 5)
                Spacer().frame(width: 8)
                SkeletonBone(height: 12, width: 64, radius: 5)
                Spacer(minLength: 0)
                SkeletonBone(height: 24, width: 54, radius: 12)
            }
        }
        .padding(.all(14 + 1))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(AppGlass.of(isDark ? .dark : .light).fill))
        .overlay(shape.strokeBorder(
            AppGlass.of(isDark ? .dark : .light).sep,
            lineWidth: 1
        ))
    }
}

