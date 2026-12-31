import SwiftUI

struct ProjectScreen: View {
    @Environment(ProjectViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var showSearch = false
    @State private var scrollOffset: CGFloat = 0
    @State private var didInit = false
    @State private var searchTask: Task<Void, Never>?
    @State private var isMounted: (() -> Bool)?

    private func onSearchChanged(_ value: String) {
        searchTask?.cancel()
        let query = value.trimmingCharacters(in: .whitespacesAndNewlines)
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            if Task.isCancelled { return }
            provider.setSearch(query)
        }
    }

    private func clearFilters() {
        searchTask?.cancel()
        searchText = ""
        showSearch = false
        provider.clearFilter()
    }

    fileprivate static let topAnchor = "project_list_top"

    private func openCreate() {
        AppRouter.shared.push(ProjectFormScreen())
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let canAdd = !perm.isInitialized || perm.can(AppPermissions.addProjects)
        let emptyStateCreates = provider.projects.isEmpty && !provider.isLoading && provider.error == nil && !provider.filter.hasActiveFilter
        let showFab = canAdd && !emptyStateCreates
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { buildAppBar(isDark) },
            body: {
            ScrollViewReader { proxy in
                ZStack {
                    ProjectListBody(isDark: isDark, scrollOffset: $scrollOffset, canAdd: canAdd, onClearFilters: clearFilters)
                    ScrollToTopButton(offset: scrollOffset, bottom: showFab ? 88 : 24) {
                        withAnimation(.flutterEaseOut(0.4)) {
                            proxy.scrollTo(ProjectScreen.topAnchor, anchor: .top)
                        }
                    }
                }
            }
            },
            floatingActionButton: {
                if showFab {
                    ProjectCreateFab { openCreate() }
                }
            }
        )
        .onAppear {
            guard !didInit else { return }
            didInit = true
            isMounted = AppRouter.shared.mountedCheck()
            Task { await provider.fetchProjects() }
        }
        .onDisappear {
            let mounted = isMounted
            DispatchQueue.main.async {
                if let mounted, !mounted() {
                    searchTask?.cancel()
                    provider.resetFilter()
                }
            }
        }
    }

    private func buildAppBar(_ isDark: Bool) -> some View {
        let scheme = MaterialScheme.of(colorScheme)
        return MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                if showSearch {
                    InputField(
                        text: $searchText,
                        decoration: InputDecoration(
                            hintText: L10n.searchProject,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                            border: InputBorder.none,
                            enabledBorder: .outline(radius: 12, color: scheme.inputBorder, width: 1),
                            focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.5)
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary),
                        autofocus: true,
                        onChanged: { v in onSearchChanged(v) }
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.trailing, 16)
                } else {
                    Text(L10n.projects)
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
                }
            },
            leading: {
                IconButtonView(
                    icon: Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: isDark ? .white : AppColors.textPrimary
                ) {
                    AppRouter.shared.pop()
                }
            },
            actions: {
                IconButtonView(
                    icon: showSearch ? Icons.close_rounded : Icons.search_rounded,
                    color: isDark ? Colors.white70 : AppColors.textSecondary
                ) {
                    showSearch.toggle()
                    if !showSearch {
                        searchTask?.cancel()
                        searchText = ""
                        provider.setSearch("")
                    }
                }
                FilterButton(isDark: isDark, count: provider.filter.activeCount) {
                    Task { await showProjectFilterSheet() }
                }
            }
        )
    }
}

private struct ProjectCreateFab: View {
    let onPressed: () -> Void

    var body: some View {
        let shape = Circle()
        MaterialTooltip(message: L10n.projectCreate) {
            Button(action: onPressed) {
                Icon(Icons.add_rounded, size: 24, color: .white)
                    .frame(width: 56, height: 56)
                    .background(
                        shape
                            .fill(AppColors.primary)
                            .shadow(color: Color.black.withValues(alpha: 0.2), radius: 2.5, x: 0, y: 1.5)
                            .shadow(color: Color.black.withValues(alpha: 0.12), radius: 4, x: 0, y: 3)
                    )
                    .contentShape(shape)
            }
            .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: .white, radius: 28))
            .accessibilityLabel(Text(L10n.projectCreate))
        }
    }
}

private struct FilterButton: View {
    let isDark: Bool
    let count: Int
    let onTap: () -> Void

    var body: some View {
        let color = count > 0 ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : (isDark ? Colors.white70 : AppColors.textSecondary)
        Button(action: onTap) {
            Icon(Icons.tune_rounded, size: 24, color: color)
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text(String(count))
                            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w800, color: .white))
                            .frame(width: 16, height: 16)
                            .background(Circle().fill(AppColors.primary))
                            .offset(x: 6, y: -5)
                    }
                }
                .padding(8)
                .frame(minWidth: 48, minHeight: 48)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: color, radius: 24))
    }
}

private struct ProjectScrollMetrics: Equatable {
    let pixels: CGFloat
    let maxExtent: CGFloat
    let viewport: CGFloat
}

private struct ProjectListBody: View {
    @Environment(ProjectViewModel.self) private var provider
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom
    let isDark: Bool
    @Binding var scrollOffset: CGFloat
    let canAdd: Bool
    let onClearFilters: () -> Void
    @State private var viewportHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0

    var body: some View {
        let isTablet = min(screenSize.width, screenSize.height) >= 600
        if provider.isLoading && provider.projects.isEmpty {
            CircularProgressIndicator(color: AppColors.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = provider.error, provider.projects.isEmpty {
            ErrorState(message: error, isDark: isDark) {
                Task { await provider.fetchProjects() }
            }
        } else {
            CenteredRefreshIndicator(onRefresh: {
                await Task { await provider.fetchProjects() }.value
            }) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id(ProjectScreen.topAnchor)
                        VStack(alignment: .leading, spacing: 0) {
                            ActiveFilterPills(filter: provider.filter, isDark: isDark)
                            Text(L10n.projectCount(provider.total))
                                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                                .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 8))
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }

                        if provider.projects.isEmpty {
                            EmptyState(isDark: isDark, filtered: provider.filter.hasActiveFilter, canCreate: canAdd, onClearFilters: onClearFilters)
                                .frame(maxWidth: .infinity, minHeight: max(0, viewportHeight - headerHeight))
                        }

                        if !provider.projects.isEmpty {
                            if isTablet {
                                LazyVGrid(
                                    columns: [
                                        GridItem(.flexible(), spacing: 12),
                                        GridItem(.flexible(), spacing: 0),
                                    ],
                                    spacing: 10
                                ) {
                                    ForEach(provider.projects.indices, id: \.self) { i in
                                        ProjectCard(project: provider.projects[i], isDark: isDark, fixedHeight: 220)
                                    }
                                }
                                .padding(EdgeInsets.fromLTRB(16, 0, 16, 0))
                            } else {
                                ForEach(provider.projects.indices, id: \.self) { i in
                                    ProjectCard(project: provider.projects[i], isDark: isDark)
                                        .padding(.bottom, 10)
                                        .padding(.horizontal, 16)
                                }
                                if provider.isLoadingMore {
                                    loadMoreIndicator
                                        .padding(.horizontal, 16)
                                }
                            }
                        }

                        if !provider.projects.isEmpty && isTablet && provider.isLoadingMore {
                            loadMoreIndicator
                        }
                        // Kartu terakhir berhenti di atas tombol naik (40pt di atas tombol +
                        // atau di 24pt bila tombol + tidak ada), tidak tertutup olehnya.
                        Color.clear.frame(height: (canAdd ? 140 : 76) + safeBottom)
                    }
                }
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: ProjectScrollMetrics.self) { g in
                    ProjectScrollMetrics(
                        pixels: g.contentOffset.y + g.contentInsets.top,
                        maxExtent: max(0, g.contentSize.height + g.contentInsets.top + g.contentInsets.bottom - g.containerSize.height),
                        viewport: g.containerSize.height
                    )
                } action: { old, new in
                    viewportHeight = new.viewport
                    if new.pixels != old.pixels && new.pixels >= new.maxExtent - 200 {
                        Task { await provider.fetchProjects(refresh: false) }
                    }
                }
                .trackScrollOffset($scrollOffset)
                .ignoresSafeArea(.container, edges: .bottom)
            }
        }
    }

    private var loadMoreIndicator: some View {
        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 24)
            .padding(16)
            .frame(maxWidth: .infinity)
    }
}

private struct ActiveFilterPills: View {
    @Environment(ProjectViewModel.self) private var provider
    let filter: ProjectFilter
    let isDark: Bool

    private static func short(_ ymd: String) -> String {
        guard let d = DateTime.tryParse(ymd) else { return ymd }
        return DateFormat("d MMM", AppDateFormatter.localeTag).format(d)
    }

    private var pills: [(String, () -> Void)] {
        var pills: [(String, () -> Void)] = []
        let provider = provider
        let filter = filter

        if let status = filter.status {
            pills.append((
                projectStatusLabel(status),
                { provider.applyFilter(filter.copyWith(status: .some(nil))) }
            ))
        }
        if filter.from != nil || filter.to != nil {
            var parts: [String] = []
            if let from = filter.from { parts.append(L10n.filterFromDate(ActiveFilterPills.short(from))) }
            if let to = filter.to { parts.append(L10n.filterToDate(ActiveFilterPills.short(to))) }
            pills.append((
                parts.joined(separator: " "),
                { provider.applyFilter(filter.copyWith(from: .some(nil), to: .some(nil))) }
            ))
        }
        if filter.sort != "created_at" || filter.order != "desc" {
            let sortLabel: String
            switch filter.sort {
            case "project_name": sortLabel = L10n.filterSortProjectName
            case "status": sortLabel = L10n.filterSortStatus
            default: sortLabel = L10n.filterSortCreatedAt
            }
            pills.append((
                "\(sortLabel) \(filter.order == "asc" ? "↑" : "↓")",
                { provider.applyFilter(filter.copyWith(sort: "created_at", order: "desc")) }
            ))
        }
        return pills
    }

    var body: some View {
        let pills = pills
        if !pills.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(pills.indices, id: \.self) { i in
                        pill(label: pills[i].0, onRemove: pills[i].1)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 32)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .frame(height: 32)
            .padding(.top, 10)
        }
    }

    private func pill(label: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)))
            Spacer().frame(width: 4)
            Icon(Icons.close_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
        }
        .padding(EdgeInsets.symmetric(horizontal: 10 + 1, vertical: 4 + 1))
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08))
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1)
            }
        )
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .pressable(action: onRemove)
    }
}

private struct AccentBarShape: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.height, rect.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct BadgeFlexible: LayoutValueKey {
    static let defaultValue = false
}

private struct BadgeRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = childSizes(proposal.width, subviews)
        let total = sizes.reduce(0) { $0 + $1.width }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? total
        return CGSize(width: width, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = childSizes(bounds.width, subviews)
        var x = bounds.minX
        for (i, sub) in subviews.enumerated() {
            sub.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(sizes[i]))
            x += sizes[i].width
        }
    }

    private func childSizes(_ available: CGFloat?, _ subviews: Subviews) -> [CGSize] {
        var sizes = [CGSize](repeating: .zero, count: subviews.count)
        var used: CGFloat = 0
        var flexCount = 0
        for (i, sub) in subviews.enumerated() {
            if sub[BadgeFlexible.self] {
                flexCount += 1
                continue
            }
            sizes[i] = sub.sizeThatFits(.unspecified)
            used += sizes[i].width
        }
        if flexCount > 0 {
            let share: CGFloat? = available.flatMap { $0.isFinite ? max(0, $0 - used) / CGFloat(flexCount) : nil }
            for (i, sub) in subviews.enumerated() where sub[BadgeFlexible.self] {
                let s = sub.sizeThatFits(ProposedViewSize(width: share, height: nil))
                sizes[i] = CGSize(width: share.map { min(s.width, $0) } ?? s.width, height: s.height)
            }
        }
        return sizes
    }
}

private struct ProjectCard: View {
    let project: ProjectModel
    let isDark: Bool
    var fixedHeight: CGFloat? = nil

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        let statusColor = projectStatusColor(project.status)
        let statusTextColor = projectStatusTextColor(project.status, isDark)
        let pct = project.completionPercent ?? 0
        let progressColor = projectProgressColor(pct, overdue: project.isOverdue)
        GlassSurface(width: .infinity, height: fixedHeight, borderRadius: .circular(14)) {
            VStack(alignment: .leading, spacing: 0) {
                AccentBarShape(radius: 3)
                    .fill(statusColor)
                    .frame(height: 3)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        BadgeRow {
                            if let shortCode = project.projectShortCode {
                                Badge(label: shortCode, color: AppColors.primary)
                                    .layoutValue(key: BadgeFlexible.self, value: true)
                                Color.clear.frame(width: 6, height: 0)
                            }
                            Badge(label: projectStatusLabel(project.status), color: statusTextColor)
                                .layoutValue(key: BadgeFlexible.self, value: true)
                            if project.isOverdue {
                                Color.clear.frame(width: 6, height: 0)
                                Badge(label: L10n.projectOverdue, color: AppColors.error)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        CardMenu(project: project, isDark: isDark)
                            .frame(width: 40, height: 40)
                    }

                    // Isi kartu diberi jarak kanan 10 (total 14, sama dengan kiri); baris
                    // kepala di atas tetap 4 supaya tombol titik tiga tidak bergeser.
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: 6)

                        Text(project.projectName)
                            .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
                            .lineLimit(2)

                        if let summary = project.projectSummary, !htmlToPlainText(summary).isEmpty {
                            Spacer().frame(height: 4)
                            Text(htmlToPlainText(summary))
                                .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white60 : AppColors.textSecondary, height: 1.4))
                                .lineLimit(2)
                        }

                        Spacer().frame(height: 12)

                        HStack(spacing: 0) {
                            LinearProgressIndicator(
                                value: Double(pct) / 100,
                                color: progressColor,
                                backgroundColor: glass.sep,
                                minHeight: 5,
                                borderRadius: 4
                            )
                            .frame(maxWidth: .infinity)
                            Spacer().frame(width: 8)
                            Text("\(pct)%" as String)
                                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).textInk(progressColor)))
                        }

                        Spacer().frame(height: 10)

                        HStack(spacing: 0) {
                            if let deadline = project.deadline {
                                Icon(
                                    project.isOverdue ? Icons.warning_amber_rounded : Icons.event_rounded,
                                    size: 12,
                                    color: project.isOverdue ? glass.textInk(AppColors.error) : glass.ink2
                                )
                                Spacer().frame(width: 2)
                                Text(DateFormat("d MMM yyyy", L10n.localeIdentifier).format(deadline))
                                    .style(TextStyle(fontSize: AppFontSize.caption, color: project.isOverdue ? glass.textInk(AppColors.error) : glass.ink2))
                            }
                            Spacer(minLength: 0)
                            if !project.members.isEmpty {
                                MemberAvatars(members: project.members, isDark: isDark)
                            }
                        }
                    }
                    .padding(.trailing, 10)
                }
                .padding(EdgeInsets.fromLTRB(14, 6, 4, 14))
            }
        }
        .contentShape(Rectangle())
        .pressable(scale: true) {
            AppRouter.shared.push(ProjectDetailScreen(projectId: project.id))
        }
    }
}

private struct CardMenu: View {
    @Environment(ProjectViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    let project: ProjectModel
    let isDark: Bool
    @State private var frame: CGRect = .zero

    private var canEdit: Bool { !perm.isInitialized || perm.can(AppPermissions.editProjects) }
    private var canDuplicate: Bool { !perm.isInitialized || perm.can(AppPermissions.addProjects) }
    private var canDelete: Bool { !perm.isInitialized || perm.can(AppPermissions.deleteProjects) }

    var body: some View {
        if canEdit || canDuplicate || canDelete {
            menuButton
        }
    }

    private var menuButton: some View {
        IconButtonView(
            icon: Icons.more_vert_rounded,
            size: 18,
            color: isDark ? Colors.white38 : AppGlass.of(isDark ? .dark : .light).ink2,
            padding: 0,
            tooltip: MaterialLocalizations.showMenuTooltip
        ) {
            Task { await showMenu() }
        }
        .frame(width: 40, height: 40)
        .clipShape(Rectangle())
        .readGlobalFrame($frame)
    }

    private func showMenu() async {
        var items: [PopupMenuItemData<String>] = []
        if canEdit {
            items.append(PopupMenuItemData(value: "edit") {
                ProjectMenuEntry(icon: Icons.edit_rounded, label: L10n.projectEdit, color: AppColors.primary, isDark: isDark)
            })
        }
        if canDuplicate {
            items.append(PopupMenuItemData(value: "duplicate") {
                ProjectMenuEntry(icon: Icons.copy_rounded, label: L10n.projectDuplicate, color: AppColors.info, isDark: isDark)
            })
        }
        if canDelete {
            items.append(PopupMenuItemData(value: "delete") {
                ProjectMenuEntry(icon: Icons.delete_outline_rounded, label: L10n.projectDelete, color: AppColors.error, isDark: isDark)
            })
        }
        let v = await PopupMenu.show(
            anchor: frame,
            items: items,
            color: AppGlass.of(isDark ? .dark : .light).menu,
            radius: 12
        )
        if v == "edit" {
            AppRouter.shared.push(ProjectFormScreen(existing: project))
        } else if v == "duplicate" {
            showProjectDuplicateSheet(project)
        } else if v == "delete" {
            showProjectDeleteDialog(project: project, provider: provider)
        }
    }
}

func showProjectDuplicateSheet(_ project: ProjectModel) {
    let provider = AppDependencies.shared.project
    Task {
        await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            barrierColor: Colors.black.withValues(alpha: 0.45),
            useSafeArea: true,
            topRadius: 0
        ) {
            DuplicateSheet(project: project, provider: provider)
        }
    }
}

private struct DuplicateSheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modal) private var modal
    let project: ProjectModel
    let provider: ProjectViewModel

    @State private var copyMembers = true
    @State private var copyMilestones = true
    @State private var copyTasks = true
    @State private var copySubtasks = false
    @State private var copyTaskMembers = false
    @State private var copyTaskNotes = false
    @State private var copyTaskComments = false
    @State private var isLoading = false

    var body: some View {
        let isDark = colorScheme == .dark
        let bgColor = AppGlass.of(colorScheme).sheet
        ShrinkWrapHeight {
            ScrollView {
                VStack(spacing: 0) {
                    Spacer().frame(height: 12)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(isDark ? Colors.white24 : AppColors.grey300)
                        .frame(width: 36, height: 4)
                    Spacer().frame(height: 20)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L10n.projectDuplicateTitle)
                            .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
                        Spacer().frame(height: 4)
                        Text(L10n.projectDuplicateSubtitle)
                            .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                        Spacer().frame(height: 16)

                        CopyOption(isDark: isDark, label: L10n.projectCopyMembers, value: copyMembers) { v in
                            copyMembers = v
                        }
                        CopyOption(isDark: isDark, label: L10n.projectCopyMilestones, value: copyMilestones) { v in
                            copyMilestones = v
                        }
                        CopyOption(isDark: isDark, label: L10n.projectCopyTasks, value: copyTasks) { v in
                            copyTasks = v
                            if !v {
                                copySubtasks = false
                                copyTaskMembers = false
                                copyTaskNotes = false
                                copyTaskComments = false
                            }
                        }
                        if copyTasks {
                            CopyOption(isDark: isDark, label: L10n.projectCopySubtasks, value: copySubtasks, onChanged: { v in
                                copySubtasks = v
                            }, indent: true)
                            CopyOption(isDark: isDark, label: L10n.projectCopyTaskMembers, value: copyTaskMembers, onChanged: { v in
                                copyTaskMembers = v
                            }, indent: true)
                            CopyOption(isDark: isDark, label: L10n.projectCopyTaskNotes, value: copyTaskNotes, onChanged: { v in
                                copyTaskNotes = v
                            }, indent: true)
                            CopyOption(isDark: isDark, label: L10n.projectCopyTaskComments, value: copyTaskComments, onChanged: { v in
                                copyTaskComments = v
                            }, indent: true)
                        }

                        Spacer().frame(height: 20)

                        ElevatedButtonView(
                            backgroundColor: AppColors.primary,
                            foregroundColor: .white,
                            minHeight: 48,
                            radius: 12,
                            padding: EdgeInsets.symmetric(vertical: 14),
                            fullWidth: true,
                            elevation: 0,
                            onPressed: isLoading ? nil : { Task { await doDuplicate() } }
                        ) {
                            if isLoading {
                                CircularProgressIndicator(color: .white, strokeWidth: 2, size: 20)
                            } else {
                                Text(L10n.projectDuplicate)
                                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.bottom, viewInsetsBottom + safeBottom + 24)
        .frame(maxWidth: .infinity)
        // Sheet kaca dengan blur seperti sheet filter (tanpa blur isi layar di
        // belakangnya ikut terbaca).
        .background(
            GlassSurface(borderRadius: .vertical(top: 20), fill: bgColor, blur: 30, elevated: false) {
                Color.clear
            }
        )
    }

    private func doDuplicate() async {
        isLoading = true

        var options: [String: Bool] = [
            "copy_members": copyMembers,
            "copy_milestones": copyMilestones,
            "copy_tasks": copyTasks,
        ]
        if copyTasks { options["copy_subtasks"] = copySubtasks }
        if copyTasks { options["copy_tasks_members"] = copyTaskMembers }
        if copyTasks { options["copy_tasks_notes"] = copyTaskNotes }
        if copyTasks { options["copy_tasks_comments"] = copyTaskComments }

        let (ok, _, err) = await provider.duplicateProject(project.id, options)

        guard modal?.isShown ?? false else { return }
        isLoading = false
        modal?.pop()

        Fluttertoast.showToast(
            msg: ok ? L10n.projectDuplicateSuccess : (err ?? L10n.projectDuplicateFailure),
            backgroundColor: ok ? AppColors.successStrong : AppColors.errorStrong,
            textColor: .white
        )
    }
}

private struct CopyOption: View {
    let isDark: Bool
    let label: String
    let value: Bool
    let onChanged: (Bool) -> Void
    var indent = false

    var body: some View {
        InkWell(radius: 8, onTap: { onChanged(!value) }) {
            HStack(spacing: 0) {
                // Garis kotak kosong harus terlihat (grey300 di sheet terang 1.3:1).
                CopyCheckbox(value: value, borderColor: isDark ? Colors.white38 : AppColors.grey600)
                    .frame(width: 20, height: 20)
                Spacer().frame(width: 10)
                Text(label)
                    .style(TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary))
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets.only(left: indent ? 16 : 0, bottom: 2))
    }
}

private struct CheckMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.15, y: rect.minY + rect.height * 0.45))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.4, y: rect.minY + rect.height * 0.7))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.85, y: rect.minY + rect.height * 0.25))
        return path
    }
}

private struct CopyCheckbox: View {
    let value: Bool
    let borderColor: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(value ? AppColors.primary : Color.clear)
            if !value {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(borderColor, lineWidth: 1)
            }
            if value {
                CheckMarkShape()
                    // Putih di kedua tema (onPrimary tema gelap #122F60 hanya 2,2:1 di atas biru).
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .butt, lineJoin: .miter))
            }
        }
        .frame(width: 18, height: 18)
        .animation(.easeOut(duration: 0.15), value: value)
    }
}

private struct Badge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(color), letterSpacing: 0.3))
            .lineLimit(1)
            .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 6).fill(color.withValues(alpha: 0.12)))
    }
}

private struct MemberAvatars: View {
    let members: [ProjectMemberModel]
    let isDark: Bool

    var body: some View {
        let show = Array(members.prefix(3))
        let extra = members.count - show.count
        ZStack(alignment: .topLeading) {
            ForEach(show.indices, id: \.self) { i in
                MiniAvatar(name: show[i].name, avatar: show[i].avatar, isDark: isDark)
                    .offset(x: CGFloat(i) * 20)
            }
            if extra > 0 {
                Text("+" + String(extra))
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: isDark ? Colors.white54 : AppColors.textSecondary))
                    .frame(width: 24, height: 24)
                    .background(
                        ZStack {
                            Circle().fill(isDark ? Colors.white12 : AppColors.grey200)
                            Circle().strokeBorder(AppGlass.of(isDark ? .dark : .light).fill, lineWidth: 1.5)
                        }
                    )
                    .offset(x: CGFloat(show.count) * 20)
            }
        }
        .frame(width: CGFloat(show.count) * 20 + 4 + (extra > 0 ? 20 : 0), height: 24, alignment: .topLeading)
    }
}

private struct MiniAvatar: View {
    let name: String
    let avatar: String?
    let isDark: Bool

    private var initials: String {
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: " ")
        if parts.count >= 2 { return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased() }
        return name.isEmpty ? "?" : String(name.prefix(1)).uppercased()
    }

    var body: some View {
        let initialsText = Text(initials)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w800, color: .white))
        Group {
            if let avatar, !avatar.isEmpty {
                CachedNetworkImage(imageUrl: avatar, placeholder: { initialsText }, errorWidget: { initialsText })
                    .frame(width: 21, height: 21)
                    .clipShape(Circle())
            } else {
                initialsText
            }
        }
        .frame(width: 24, height: 24)
        .background(
            ZStack {
                Circle().fill(LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle().strokeBorder(AppGlass.of(isDark ? .dark : .light).fill, lineWidth: 1.5)
            }
        )
    }
}

private struct EmptyState: View {
    let isDark: Bool
    let filtered: Bool
    let canCreate: Bool
    let onClearFilters: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.folder_open_rounded, size: 36, color: AppColors.primary.withValues(alpha: 0.5))
                .frame(width: 72, height: 72)
                .background(Circle().fill(AppColors.primary.withValues(alpha: 0.08)))
            Spacer().frame(height: 16)
            Text(filtered ? L10n.projectEmptyFiltered : L10n.projectEmpty)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 8)
            Text(filtered ? L10n.projectEmptyFilteredSubtitle : L10n.projectEmptySubtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2, height: 1.5))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 20)
            if filtered {
                TextButtonView(
                    padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 16),
                    onPressed: onClearFilters
                ) {
                    HStack(spacing: 0) {
                        Icon(Icons.filter_list_off_rounded, size: 16, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                        Spacer().frame(width: 8)
                        Text(L10n.clearFilter).style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
                    }
                }
            } else if canCreate {
                HStack(spacing: 0) {
                    Icon(Icons.add_rounded, size: 18, color: .white)
                    Spacer().frame(width: 6)
                    Text(L10n.projectCreate)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: .white))
                }
                .padding(EdgeInsets.symmetric(horizontal: 20, vertical: 10))
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], startPoint: .leading, endPoint: .trailing))
                        .boxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 12, offset: .offset(0, 4))
                )
                .contentShape(Rectangle())
                .pressable {
                    AppRouter.shared.push(ProjectFormScreen())
                }
            }
        }
        .padding(32)
    }
}

private struct ErrorState: View {
    let message: String
    let isDark: Bool
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error)
            Spacer().frame(height: 16)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 16)
            TextButtonView(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minHeight: 40,
                radius: 20,
                onPressed: onRetry
            ) {
                Text(L10n.retry)
                    .style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
                    .frame(minWidth: 40)
            }
            .frame(minHeight: 48)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
