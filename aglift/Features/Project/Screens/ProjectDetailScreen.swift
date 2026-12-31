import SwiftUI
import UIKit

// Header memakai palet kartu sapaan dashboard (navy + steel), bukan warna status.
private enum HeaderPalette {
    static let navy = Color(hex: 0xFF00284F)
    static let steel = Color(hex: 0xFFB8D2EC)
    static let hairline = Color(.sRGB, red: 150 / 255, green: 190 / 255, blue: 230 / 255, opacity: 0.22)
    static let gradient = LinearGradient(
        stops: [
            .init(color: Color(hex: 0xFF0A3463), location: 0),
            .init(color: Color(hex: 0xFF00284F), location: 0.6),
            .init(color: Color(hex: 0xFF001A36), location: 1),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct ProjectDetailScreen: View {
    static let tabDiscussion = 3

    let projectId: Int

    @Environment(ProjectViewModel.self) private var provider
    @Environment(ProjectDiscussionViewModel.self) private var discussionProvider
    @Environment(\.colorScheme) private var colorScheme

    @State private var didInit = false
    @State private var tabIndex = 0
    @State private var tabValue: CGFloat = 0
    @State private var tabAnimationTarget: Int?
    @State private var pagerPosition = ScrollPosition(x: 0)
    @State private var warp: TabWarp?
    @State private var collapse: CGFloat = 0
    @State private var isCollapsed = false

    init(projectId: Int, initialTab: Int = 0) {
        self.projectId = projectId
        _tabIndex = State(initialValue: initialTab)
        _tabValue = State(initialValue: CGFloat(initialTab))
        _pagerPosition = State(initialValue: ScrollPosition(x: CGFloat(initialTab) * UIScreen.main.bounds.width))
    }

    var body: some View {
        let isDark = colorScheme == .dark
        Group {
            if provider.isLoadingDetail {
                loadingScaffold(isDark: isDark)
            } else if let error = provider.detailError, provider.currentProject?.id != projectId {
                DetailErrorScaffold(
                    isDark: isDark,
                    message: error,
                    onRetry: { Task { await provider.fetchProjectDetail(projectId) } }
                )
            } else if let project = provider.currentProject, project.id == projectId {
                detailBody(isDark: isDark, project: project)
            } else {
                loadingScaffold(isDark: isDark)
            }
        }
        .onAppear {
            guard !didInit else { return }
            didInit = true
            Task { await provider.fetchProjectDetail(projectId) }
            Task { await discussionProvider.fetchCategories() }
        }
        .onChange(of: provider.isLoadingDetail) { _, loading in
            if loading { collapse = 0 }
        }
    }

    private func loadingScaffold(isDark: Bool) -> some View {
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: HeaderPalette.navy,
                    foregroundColor: .white,
                    systemOverlayStyle: .lightContent,
                    title: { EmptyView() },
                    leading: {
                        IconButtonView(icon: Icons.arrow_back_ios_new_rounded, size: 20, color: .white, tooltip: L10n.back) {
                            AppRouter.shared.pop()
                        }
                    }
                )
            },
            body: {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        )
    }

    private func detailBody(isDark: Bool, project: ProjectModel) -> some View {
        GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top
            let width = proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing
            let height = proxy.size.height + top + proxy.safeAreaInsets.bottom
            let titleHeight = headerTitleHeight(project: project, screenW: width)
            let expandedHeight = computeExpandedHeight(titleHeight: titleHeight)
            let metrics = HeaderMetrics(
                maxExtent: max(top + expandedHeight, top + 56 + 48),
                minExtent: top + 56 + 48,
                viewport: height,
                // Judul besar habis tergulir ke bawah toolbar pada jarak 4 + tingginya;
                // toolbar berganti ke judul satu baris tepat saat itu, supaya dua judul
                // tidak pernah tampil bersamaan.
                titleThreshold: min(max(4 + titleHeight - 2, 8), 400)
            )
            ZStack(alignment: .top) {
                pager(isDark: isDark, project: project, metrics: metrics, width: width, height: height)
                DetailSliverAppBar(
                    isDark: isDark,
                    project: project,
                    provider: provider,
                    projectId: projectId,
                    metrics: metrics,
                    statusBarH: top,
                    width: width,
                    collapse: collapse,
                    isCollapsed: isCollapsed,
                    tabIndex: tabIndex,
                    tabValue: warp?.barValue(pagerValue: tabValue) ?? tabValue,
                    warp: warp,
                    onTabTap: { i in animateToTab(i, width: width) }
                )
            }
            #if DEBUG
            .onAppear {
                if let tab = DebugLaunch.consumeInt("AGLIFT_PROJECT_TAB") {
                    DebugLaunch.after(1.5) { animateToTab(tab, width: width) }
                }
                // Alat uji menggulir isi tanpa gestur, jadi kepala tidak ikut terlipat;
                // kunci ini melipatnya langsung: "<detik>" (penuh) atau "<detik>:<jarak>"
                // (dipakai bersama AGLIFT_SCROLL_END / AGLIFT_SCROLL_TO).
                if let spec = DebugLaunch.consume("AGLIFT_PROJECT_COLLAPSE") {
                    let parts = spec.split(separator: ":").compactMap { Double($0) }
                    if let delay = parts.first {
                        let distance = parts.count > 1 ? CGFloat(parts[1]) : metrics.delta
                        DebugLaunch.after(delay) { updateCollapse(distance, metrics: metrics) }
                    }
                }
            }
            #endif
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container)
        }
        .ignoresSafeArea(.keyboard)
    }

    private func pager(isDark: Bool, project: ProjectModel, metrics: HeaderMetrics, width: CGFloat, height: CGFloat) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    Group {
                        if isPageVisible(i, width: width) {
                            page(i, isDark: isDark, project: project, metrics: metrics, width: width)
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: width, height: height)
                    .opacity(warp?.slot == i ? 0 : 1)
                    .offset(x: warp?.from == i ? CGFloat(warp!.slot - i) * width : 0)
                    .zIndex(warp?.from == i ? 1 : 0)
                }
            }
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition($pagerPosition)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.x + geo.contentInsets.leading
        } action: { _, x in
            handlePagerScroll(x: x, width: width)
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle { settlePager() }
        }
        .onAppear {
            pagerPosition.scrollTo(x: CGFloat(tabIndex) * width)
        }
    }

    @ViewBuilder
    private func page(_ i: Int, isDark: Bool, project: ProjectModel, metrics: HeaderMetrics, width: CGFloat) -> some View {
        let onScroll: (CGFloat) -> Void = { p in updateCollapse(p, metrics: metrics) }
        switch i {
        case 0:
            OverviewTab(project: project, provider: provider, isDark: isDark, metrics: metrics, collapse: collapse, isActive: tabIndex == 0, onScroll: onScroll, onOpenTab: { tab in animateToTab(tab, width: width) })
        case 1:
            MembersTab(provider: provider, isDark: isDark, metrics: metrics, collapse: collapse, isActive: tabIndex == 1, onScroll: onScroll)
        case 2:
            MilestonesTab(provider: provider, isDark: isDark, metrics: metrics, collapse: collapse, isActive: tabIndex == 2, onScroll: onScroll)
        default:
            DiscussionTab(isDark: isDark, projectId: projectId, metrics: metrics, collapse: collapse, isActive: tabIndex == 3, onScroll: onScroll)
        }
    }

    private func isPageVisible(_ i: Int, width: CGFloat) -> Bool {
        if let w = warp {
            if i == w.slot { return false }
            if i == w.from { return !w.launched || abs(tabValue - CGFloat(w.slot)) * width < width - 0.5 }
        }
        return abs(tabValue - CGFloat(i)) * width < width - 0.5
    }

    private func handlePagerScroll(x: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let value = x / width
        tabValue = value
        if let w = warp, !w.launched {
            if abs(value - CGFloat(w.slot)) < 0.001 {
                warp?.launched = true
                DispatchQueue.main.async {
                    withAnimation(.flutterEase(0.3)) {
                        pagerPosition.scrollTo(x: CGFloat(w.target) * width)
                    }
                }
            }
            return
        }
        if let target = tabAnimationTarget {
            if abs(value - CGFloat(target)) < 0.001 {
                tabAnimationTarget = nil
                warp = nil
            }
            return
        }
        if abs(value - CGFloat(tabIndex)) > 1.0 {
            tabIndex = min(max(Int(value.rounded()), 0), 3)
        }
    }

    private func settlePager() {
        guard tabAnimationTarget == nil else { return }
        let idx = min(max(Int(tabValue.rounded()), 0), 3)
        if idx != tabIndex { tabIndex = idx }
    }

    private func animateToTab(_ i: Int, width: CGFloat) {
        guard i != tabIndex || abs(tabValue - CGFloat(i)) > 0.001 else { return }
        let from = tabIndex
        tabIndex = i
        tabAnimationTarget = i
        if abs(i - from) > 1 {
            let slot = i > from ? i - 1 : i + 1
            warp = TabWarp(from: from, slot: slot, target: i, launched: false)
            var jump = Transaction()
            jump.disablesAnimations = true
            withTransaction(jump) {
                pagerPosition.scrollTo(x: CGFloat(slot) * width)
            }
        } else {
            withAnimation(.flutterEase(0.3)) {
                pagerPosition.scrollTo(x: CGFloat(i) * width)
            }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            if tabAnimationTarget == i {
                tabAnimationTarget = nil
                if let w = warp {
                    if !w.launched { pagerPosition.scrollTo(x: CGFloat(w.target) * width) }
                    warp = nil
                }
            }
        }
    }

    private func updateCollapse(_ p: CGFloat, metrics: HeaderMetrics) {
        let c = min(max(p, 0), metrics.delta)
        if c != collapse { collapse = c }
        // Toolbar berganti ke judul satu baris ketika judul besar habis tergulir
        // ke bawah toolbar (seperti judul besar iOS).
        let collapsed = c > metrics.titleThreshold
        if collapsed != isCollapsed { isCollapsed = collapsed }
    }

    private func measureText(_ text: String, font: UIFont = UIFont.systemFont(ofSize: AppFontSize.small, weight: .semibold)) -> CGFloat {
        return (text as NSString).size(withAttributes: [.font: font]).width
    }

    // Tinggi kepala saat terbuka, TIDAK termasuk status bar. Dari atas: toolbar 56 (chip kode +
    // status ada di toolbar) + 4 + judul (1 atau 2 baris) + 8 + baris tenggat + 10 + baris
    // progres + 64 (baris tab 48 + jarak 16).
    private func computeExpandedHeight(titleHeight: CGFloat) -> CGFloat {
        return 56 + 4 + titleHeight + 8 + HeaderLayout.metaHeight + 10 + HeaderLayout.progressHeight + 64
    }

    // Tinggi judul di kepala: 1 atau 2 baris.
    private func headerTitleHeight(project: ProjectModel, screenW: CGFloat) -> CGFloat {
        let availableW = screenW - 40
        let titleFont = UIFont(name: AppFont.flutterFontName(family: .w400, requested: .w800, size: AppFontSize.display), size: AppFontSize.display) ?? AppFont.uiInter(AppFontSize.display, .w800)
        let nameWraps = measureText(project.projectName, font: titleFont) > availableW
        return HeaderLayout.titleLine * (nameWraps ? 2 : 1)
    }
}

/// Ukuran isi kepala (dipakai tampilan DAN hitungan tinggi kepala; jaga agar sama).
private enum HeaderLayout {
    // Tinggi baris judul dibuat bulat: 22 x 1.25 = 27,5 menjatuhkan baris di setengah
    // piksel, dan Flutter serta SwiftUI membulatkannya ke arah berbeda (geser 1 pt).
    static let titleLine: CGFloat = 28
    static let metaHeight: CGFloat = 22
    // 20 = tinggi baris teks persen (14 x 20/14). Dengan 18, teksnya meluap 2 px dan
    // tidak lagi sejajar tengah dengan batang progres.
    static let progressHeight: CGFloat = 20
}

private struct HeaderMetrics {
    let maxExtent: CGFloat
    let minExtent: CGFloat
    let viewport: CGFloat
    /// Jarak gulir saat toolbar berganti dari chip kode + status ke judul satu baris.
    let titleThreshold: CGFloat

    var delta: CGFloat { max(0, maxExtent - minExtent) }
    var bodyHeight: CGFloat { max(0, viewport - minExtent) }
}

private struct DetailSliverAppBar: View {
    let isDark: Bool
    let project: ProjectModel
    let provider: ProjectViewModel
    let projectId: Int
    let metrics: HeaderMetrics
    let statusBarH: CGFloat
    let width: CGFloat
    let collapse: CGFloat
    let isCollapsed: Bool
    let tabIndex: Int
    let tabValue: CGFloat
    let warp: TabWarp?
    let onTabTap: (Int) -> Void

    var body: some View {
        let currentExtent = metrics.maxExtent - collapse
        let barShape = UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24)
        ZStack(alignment: .top) {
            barShape
                .fill(HeaderPalette.navy)
                .frame(height: currentExtent)
                .allowsHitTesting(false)

            AppBarBackground(project: project, toolbarBottom: collapse + statusBarH + 56)
            .frame(height: metrics.maxExtent)
            .offset(y: -collapse)
            .opacity(backgroundOpacity)
            .frame(width: width, height: currentExtent, alignment: .top)
            .clipped()
            .allowsHitTesting(false)

            toolbar
                .frame(width: width, height: 56)
                .padding(.top, statusBarH)
                .frame(width: width, height: currentExtent, alignment: .top)

            DetailTabBar(
                width: width,
                tabIndex: tabIndex,
                tabValue: tabValue,
                warp: warp,
                onTap: onTabTap
            )
            .frame(width: width, height: 48)
            .frame(width: width, height: currentExtent, alignment: .bottom)
        }
        .frame(width: width, height: currentExtent, alignment: .top)
        .statusBarStyle(.lightContent)
    }

    private var backgroundOpacity: Double {
        let delta = metrics.delta
        guard delta > 0 else { return 1 }
        let t = min(max(collapse / delta, 0), 1)
        let fadeStart = max(0, 1 - 56 / delta)
        let transformed: CGFloat
        if t <= fadeStart {
            transformed = 0
        } else if t >= 1 {
            transformed = 1
        } else {
            transformed = (t - fadeStart) / (1 - fadeStart)
        }
        return Double(1 - transformed)
    }

    private var toolbar: some View {
        let statusLabel = projectStatusLabel(project.status)
        let statusDot = projectStatusDotColor(project.status)
        return HStack(spacing: 0) {
            IconButtonView(icon: Icons.arrow_back_ios_new_rounded, size: 20, color: .white) {
                AppRouter.shared.pop()
            }
            .frame(width: 56, height: 56)
            // Terbuka: chip kode + status di baris toolbar. Terlipat: keduanya berganti
            // menjadi judul satu baris + status.
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    if let code = project.projectShortCode, !code.isEmpty {
                        WhiteBadge(label: code, small: true)
                        Spacer().frame(width: 6)
                    }
                    WhiteBadge(label: statusLabel, pill: true, dot: statusDot)
                    Spacer(minLength: 0)
                }
                .opacity(isCollapsed ? 0.0 : 1.0)
                .animation(.linear(duration: 0.2), value: isCollapsed)
                HStack(spacing: 0) {
                    Text(project.projectName)
                        .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: .white))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    WhiteBadge(label: statusLabel, pill: true, dot: statusDot)
                        .padding(.leading, 8)
                }
                .opacity(isCollapsed ? 1.0 : 0.0)
                .animation(.linear(duration: 0.2), value: isCollapsed)
            }
            .replaceDefaultTextStyle(TextStyle.appBarTitle.copyWith(color: .white))
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            AppBarMenu(isDark: isDark, project: project, provider: provider, projectId: projectId)
        }
    }
}

private struct AppBarMenu: View {
    @Environment(PermissionViewModel.self) private var perm
    let isDark: Bool
    let project: ProjectModel
    let provider: ProjectViewModel
    let projectId: Int

    var body: some View {
        let canEdit = !perm.isInitialized || perm.can(AppPermissions.editProjects)
        let canDuplicate = !perm.isInitialized || perm.can(AppPermissions.addProjects)
        let canDelete = !perm.isInitialized || perm.can(AppPermissions.deleteProjects)
        if canEdit || canDuplicate || canDelete {
            PopupMenuIconButton(
                icon: Icons.more_vert_rounded,
                size: 24,
                color: .white,
                menuColor: AppGlass.of(isDark ? .dark : .light).menu,
                items: {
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
                    return items
                },
                onSelected: { v in
                    Task { await onSelected(v) }
                }
            )
        }
    }

    private func onSelected(_ v: String) async {
        if v == "edit" {
            _ = await AppRouter.shared.pushForResult(ProjectFormScreen(existing: project))
            Task { await provider.fetchProjectDetail(projectId) }
        } else if v == "duplicate" {
            showProjectDuplicateSheet(project)
        } else if v == "delete" {
            showProjectDeleteDialog(
                project: project,
                provider: provider,
                onDeleted: { AppRouter.shared.pop() }
            )
        }
    }
}

private struct PopupMenuIconButton: View {
    let icon: IconData
    var size: CGFloat = 24
    let color: Color
    let menuColor: Color
    let items: () -> [PopupMenuItemData<String>]
    let onSelected: (String) -> Void

    @State private var frame: CGRect = .zero

    var body: some View {
        IconButtonView(icon: icon, size: size, color: color, tooltip: MaterialLocalizations.showMenuTooltip) {
            Task {
                if let value = await PopupMenu.show(anchor: frame, items: items(), color: menuColor, radius: 12) {
                    onSelected(value)
                }
            }
        }
        .readGlobalFrame($frame)
    }
}

private struct AppBarBackground: View {
    let project: ProjectModel
    /// Tepi bawah toolbar dalam koordinat latar (latar ikut naik saat kepala terlipat).
    let toolbarBottom: CGFloat

    // Isi rata bawah; urutan dan ukurannya harus sama dengan hitungan di
    // computeExpandedHeight (judul, 8, baris tenggat, 10, baris progres).
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            Text(project.projectName)
                .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w800, color: .white, height: HeaderLayout.titleLine / AppFontSize.display))
                .lineLimit(2)
            Spacer().frame(height: 8)
            HeaderMeta(project: project)
            Spacer().frame(height: 10)
            HeaderProgress(pct: project.completionPercent ?? 0)
        }
        .padding(EdgeInsets.fromLTRB(20, 0, 20, 64))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        // Isi yang tergulir ke atas tidak boleh menimpa baris toolbar: bagian yang masuk
        // ke bawah toolbar dipudarkan habis dalam 12 pt terakhir.
        .mask(alignment: .top) {
            VStack(spacing: 0) {
                Color.clear.frame(height: max(0, toolbarBottom - 12))
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 12)
                Color.black
            }
        }
        .background(
            HeaderPalette.gradient
                .overlay(alignment: .topTrailing) {
                    // Cahaya lembut di kanan atas, sama dengan kartu sapaan dashboard.
                    Circle()
                        .fill(RadialGradient(
                            colors: [Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.45), Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0)],
                            center: .center,
                            startRadius: 0,
                            endRadius: 110
                        ))
                        .frame(width: 220, height: 220)
                        .offset(x: 60, y: -70)
                }
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24))
                .allowsHitTesting(false)
        )
    }
}

/// Satu baris tenggat di kepala: rentang tanggal + sisa hari / terlambat, atau
/// "Selesai pada ..." untuk proyek selesai, atau "Tanpa Deadline".
private struct HeaderMeta: View {
    let project: ProjectModel

    var body: some View {
        let loc = L10n.languageCode == "id" ? "id_ID" : "en_US"
        let info = resolve(full: DateFormat("d MMM yyyy", loc), short: DateFormat("d MMM", loc))
        HStack(spacing: 0) {
            Icon(info.icon, size: 14, color: info.iconColor)
            Spacer().frame(width: 6)
            Text(info.text)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w500, color: HeaderPalette.steel))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if info.showChip, let deadline = project.deadline {
                Spacer().frame(width: 8)
                ProjectDeadlineChip(deadline: deadline)
            }
        }
        .frame(height: HeaderLayout.metaHeight)
    }

    private func resolve(full: DateFormat, short: DateFormat) -> (icon: IconData, iconColor: Color, text: String, showChip: Bool) {
        if project.isCompleted {
            var text = project.completedOn.map { "\(L10n.projectCompletedOn) \(full.format($0))" } ?? range(full: full, short: short)
            if text.isEmpty { text = projectStatusLabel(project.status) }
            return (Icons.check_circle_rounded, projectStatusDotColor("completed"), text, false)
        }
        if project.deadline != nil {
            return (Icons.event_rounded, HeaderPalette.steel, range(full: full, short: short), true)
        }
        let text = project.startDate.map { "\(full.format($0)) · \(L10n.projectNoDeadline)" } ?? L10n.projectNoDeadline
        return (Icons.event_busy_rounded, HeaderPalette.steel, text, false)
    }

    /// "12 Okt – 5 Des 2026"; tahun mulai ikut ditulis bila berbeda tahun.
    private func range(full: DateFormat, short: DateFormat) -> String {
        let s = project.startDate
        guard let d = project.deadline else { return s.map { full.format($0) } ?? "" }
        guard let s else { return full.format(d) }
        let a = s.year == d.year ? short.format(s) : full.format(s)
        return "\(a) – \(full.format(d))"
    }
}

private struct HeaderProgress: View {
    let pct: Int

    var body: some View {
        HStack(spacing: 0) {
            LinearProgressIndicator(
                value: Double(pct) / 100,
                color: .white,
                backgroundColor: Color.white.withValues(alpha: 0.2),
                minHeight: 6,
                borderRadius: 4
            )
            .frame(maxWidth: .infinity)
            Spacer().frame(width: 10)
            Text("\(pct)%")
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: .white))
                .fixedSize()
        }
        .frame(height: HeaderLayout.progressHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.projectProgress)
        .accessibilityValue("\(pct)%")
    }
}

private struct WhiteBadge: View {
    let label: String
    var small = false
    var pill = false
    var dot: Color? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: pill ? 20 : 6)
        HStack(spacing: 6) {
            if let dot {
                Circle().fill(dot).frame(width: 7, height: 7)
            }
            // Chip kode (small) boleh terpotong bila kodenya panjang; lencana status tidak.
            Text(label)
                .style(TextStyle(fontSize: small ? AppFontSize.micro : AppFontSize.caption, fontWeight: .w700, color: .white, letterSpacing: small ? 0.5 : 0))
                .lineLimit(1)
                .fixedSize(horizontal: !small, vertical: false)
        }
            .padding(.horizontal, (pill ? 10 : 8) + (pill ? 1 : 0))
            .padding(.vertical, (small ? 2 : 4) + (pill ? 1 : 0))
            .background(shape.fill(Color.white.withValues(alpha: 0.2)))
            .overlay {
                if pill {
                    shape.strokeBorder(Color.white.withValues(alpha: 0.4), lineWidth: 1)
                }
            }
    }
}

private struct DetailTabBar: View {
    let width: CGFloat
    let tabIndex: Int
    let tabValue: CGFloat
    let warp: TabWarp?
    let onTap: (Int) -> Void

    var body: some View {
        // Segmented control ala dashboard: track navy tipis (40) + jarak bawah 8,
        // tab aktif pil putih dengan teks navy, tab lain steel.
        let tabWidth = max(0, (width - 32) / 4)
        let labels = [L10n.projectOverview, L10n.taskMembers, L10n.taskMilestone, L10n.projectDiscussion]
        let trackShape = RoundedRectangle(cornerRadius: 20)
        let indicatorShape = RoundedRectangle(cornerRadius: 16)
        let clampedValue = min(max(tabValue, 0), 3)
        ZStack(alignment: .topLeading) {
            trackShape
                .fill(Color.white.withValues(alpha: 0.08))
                .overlay { trackShape.strokeBorder(HeaderPalette.hairline, lineWidth: 1) }
                .frame(width: max(0, width - 32), height: 40)
                .offset(x: 16)
                .allowsHitTesting(false)

            indicatorShape
                .fill(Color.white)
                .shadowLayers(indicatorShape, [BoxShadow(color: Color.black.withValues(alpha: 0.18), blurRadius: 6, offset: .offset(0, 2))])
                .frame(width: max(0, tabWidth - 8), height: 32)
                .offset(x: 16 + clampedValue * tabWidth + 4, y: 4)
                .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    let t = warp.map { $0.labelDistance(i, barValue: tabValue) } ?? min(abs(tabValue - CGFloat(i)), 1)
                    Button {
                        AppHaptics.play(.selection)
                        onTap(i)
                    } label: {
                        // 16, bukan 32: dengan 32 label "Discussion" (bahasa Inggris) terpotong.
                        MarqueeTabLabel(text: labels[i], isActive: tabIndex == i, availableWidth: max(0, tabWidth - 16))
                            .replaceDefaultTextStyle(TextStyle.titleSmall.copyWith(
                                fontSize: AppFontSize.body,
                                fontWeight: t < 0.5 ? .w700 : .w500,
                                color: Color.lerp(HeaderPalette.navy, HeaderPalette.steel, Double(t))
                            ))
                            .frame(width: tabWidth, height: 36)
                            .padding(.top, 2)
                            .padding(.bottom, 2)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(pressedOpacity: 0.08, pressedColor: .white, radius: 20))
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(width: width, height: 48, alignment: .topLeading)
    }
}

private struct MarqueeTabLabel: View {
    let text: String
    let isActive: Bool
    let availableWidth: CGFloat

    @State private var textWidth: CGFloat = 0
    @State private var scrollX: CGFloat = 0
    @State private var animating = false

    var body: some View {
        Text(text)
            .style(nil)
            .lineLimit(1)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { textWidth = $0 }
            .offset(x: -scrollX)
            .frame(width: min(textWidth, availableWidth), alignment: .leading)
            .clipped()
            .onChange(of: isActive) { old, new in
                if new && !old { runMarquee() }
            }
    }

    private func runMarquee() {
        if animating { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            let maxExtent = max(0, textWidth - availableWidth)
            if maxExtent <= 0 { return }
            animating = true
            let forwardMs = min(max(Int((maxExtent * 20).rounded()), 700), 2800)
            let forward = Double(forwardMs) / 1000
            withAnimation(.flutterEaseInOut(forward)) { scrollX = maxExtent }
            try? await Task.sleep(for: .milliseconds(forwardMs))
            try? await Task.sleep(for: .milliseconds(300))
            withAnimation(.flutterEaseOut(0.45)) { scrollX = 0 }
            try? await Task.sleep(for: .milliseconds(450))
            animating = false
        }
    }
}

private struct NestedTabPage<Pinned: View, Content: View, Overlay: View>: View {
    let metrics: HeaderMetrics
    let collapse: CGFloat
    let isActive: Bool
    let pinnedHeight: CGFloat
    let onScroll: (CGFloat) -> Void
    let pinned: () -> Pinned
    let content: (CGFloat) -> Content
    let overlay: (CGFloat) -> Overlay

    private let initialOffset: CGFloat
    @State private var position: ScrollPosition
    @State private var offset: CGFloat
    @State private var phase: ScrollPhase = .idle
    @State private var ready = false

    init(
        metrics: HeaderMetrics,
        collapse: CGFloat,
        isActive: Bool,
        pinnedHeight: CGFloat = 0,
        onScroll: @escaping (CGFloat) -> Void,
        @ViewBuilder pinned: @escaping () -> Pinned,
        @ViewBuilder content: @escaping (CGFloat) -> Content,
        @ViewBuilder overlay: @escaping (CGFloat) -> Overlay
    ) {
        self.metrics = metrics
        self.collapse = collapse
        self.isActive = isActive
        self.pinnedHeight = pinnedHeight
        self.onScroll = onScroll
        self.pinned = pinned
        self.content = content
        self.overlay = overlay
        self.initialOffset = collapse
        _position = State(initialValue: ScrollPosition(y: collapse))
        _offset = State(initialValue: collapse)
    }

    var body: some View {
        let delta = metrics.delta
        let own = min(max(offset, 0), delta)
        let inner = max(0, offset - delta)
        let contentHeight = max(0, metrics.bodyHeight - pinnedHeight)
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                Color.clear.frame(height: metrics.maxExtent)
                if pinnedHeight > 0 {
                    pinned()
                        .frame(height: pinnedHeight)
                        .offset(y: inner)
                        .zIndex(1)
                }
                content(max(0, contentHeight - (delta - own)))
                    .frame(maxWidth: .infinity, minHeight: contentHeight, alignment: .top)
                    .mask(alignment: .top) {
                        Rectangle().padding(.top, pinnedHeight > 0 ? inner : 0)
                    }
            }
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, new in
            handleOffset(new)
        }
        .onScrollPhaseChange { _, new in
            phase = new
            if new != .idle { ready = true }
        }
        .mask(alignment: .top) {
            Rectangle().padding(.top, max(0, metrics.maxExtent - own))
        }
        .overlay(alignment: .bottomTrailing) {
            overlay(delta - own)
        }
        .onAppear {
            position.scrollTo(y: initialOffset)
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                ready = true
            }
        }
    }

    private func handleOffset(_ new: CGFloat) {
        offset = new
        if !ready && abs(new - initialOffset) < 1 { ready = true }
        guard isActive else { return }
        let clamped = min(max(new, 0), metrics.delta)
        if phase != .idle || (ready && clamped < collapse - 0.5) {
            onScroll(new)
        }
    }
}

private struct OverviewTab: View {
    let project: ProjectModel
    let provider: ProjectViewModel
    let isDark: Bool
    let metrics: HeaderMetrics
    let collapse: CGFloat
    let isActive: Bool
    let onScroll: (CGFloat) -> Void
    let onOpenTab: (Int) -> Void
    @Environment(\.safeBottom) private var safeBottom
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider

    var body: some View {
        let fmt = DateFormat("d MMM yyyy", L10n.languageCode == "id" ? "id_ID" : "en_US")
        // Ringkasan anggota/milestone di Ikhtisar mengikuti izin tabnya.
        let access = AccessRules(perm: perm, entity: entityProvider)
        let showMembers = access.canViewProjectMembers && !provider.members.isEmpty
        let showMilestones = access.canViewMilestones(project) && !provider.milestones.isEmpty
        NestedTabPage(metrics: metrics, collapse: collapse, isActive: isActive, onScroll: onScroll) {
            EmptyView()
        } content: { _ in
            VStack(alignment: .leading, spacing: 0) {
                InfoCard(
                    project: project,
                    members: showMembers ? provider.members : [],
                    isDark: isDark,
                    fmt: fmt,
                    onOpenMembers: { onOpenTab(1) }
                )
                if let summary = project.projectSummary, !htmlToPlainText(summary).isEmpty {
                    Spacer().frame(height: 12)
                    TextCard(isDark: isDark, label: L10n.projectSummaryLabel, text: summary, icon: Icons.subject_rounded)
                }
                // Catatan yang kosong ("" atau hanya tag HTML) tidak ditampilkan.
                if let notes = project.notes, !htmlToPlainText(notes).isEmpty {
                    Spacer().frame(height: 12)
                    TextCard(isDark: isDark, label: L10n.projectNotesLabel, text: notes, icon: Icons.sticky_note_2_outlined)
                }
                if showMilestones {
                    Spacer().frame(height: 12)
                    MilestonePreviewCard(
                        milestones: provider.milestones,
                        isDark: isDark,
                        fmt: fmt,
                        onOpen: { onOpenTab(2) }
                    )
                }
            }
            .padding(EdgeInsets.fromLTRB(16, 16, 16, 40 + safeBottom))
        } overlay: { _ in
            EmptyView()
        }
    }
}

private struct InfoCard: View {
    let project: ProjectModel
    let members: [ProjectMemberModel]
    let isDark: Bool
    let fmt: DateFormat
    let onOpenMembers: () -> Void

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        ProjectSectionCard(isDark: isDark, padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4)) {
            VStack(spacing: 0) {
                ProjectInfoRow(
                    icon: Icons.play_circle_outline_rounded,
                    label: L10n.projectStartDate,
                    value: project.startDate.map { fmt.format($0) } ?? "-",
                    isDark: isDark
                )
                divider(glass)
                ProjectInfoRow(
                    icon: Icons.event_rounded,
                    label: L10n.projectDeadlineLabel,
                    value: project.deadline.map { fmt.format($0) } ?? L10n.projectNoDeadline,
                    isDark: isDark,
                    valueColor: project.isOverdue ? glass.textInk(AppColors.error) : nil
                )
                if let completedOn = project.completedOn {
                    divider(glass)
                    ProjectInfoRow(
                        icon: Icons.check_circle_outline_rounded,
                        label: L10n.projectCompletedOn,
                        value: fmt.format(completedOn),
                        isDark: isDark,
                        valueColor: glass.textInk(AppColors.success)
                    )
                }
                if let admin = project.projectAdminName {
                    divider(glass)
                    ProjectInfoRow(icon: Icons.person_outline_rounded, label: L10n.projectAdmin, value: admin, isDark: isDark)
                }
                if let category = project.categoryName {
                    divider(glass)
                    ProjectInfoRow(icon: Icons.category_outlined, label: L10n.projectCategory, value: category, isDark: isDark)
                }
                if let hours = project.hoursAllocated {
                    divider(glass)
                    ProjectInfoRow(
                        icon: Icons.timer_outlined,
                        label: L10n.projectAllocatedHours,
                        value: "\(dartToStringAsFixed0(hours)) \(L10n.hoursUnit)",
                        isDark: isDark
                    )
                }
                if let budget = project.projectBudget {
                    divider(glass)
                    ProjectInfoRow(
                        icon: Icons.account_balance_wallet_outlined,
                        label: L10n.projectBudget,
                        value: "\(project.currencySymbol ?? project.currencyCode ?? "") \(numberFormatGrouped(budget))".trimmingCharacters(in: .whitespaces),
                        isDark: isDark
                    )
                }
                // Anggota: tumpukan avatar; ketuk untuk membuka tab Anggota.
                if !members.isEmpty {
                    divider(glass)
                    ProjectInfoRow(
                        icon: Icons.people_outline_rounded,
                        label: L10n.taskMembers,
                        isDark: isDark,
                        onTap: onOpenMembers,
                        valueWidget: AnyView(
                            HStack(spacing: 0) {
                                MemberAvatarStack(members: members, isDark: isDark)
                                Spacer().frame(width: 4)
                                Icon(Icons.chevron_right_rounded, size: 18, color: glass.ink2)
                            }
                        )
                    )
                }
            }
        }
    }

    private func divider(_ glass: AppGlass) -> some View {
        FDivider(height: 1, thickness: 1, indent: 30, color: glass.sep)
    }
}

private struct TextCard: View {
    let isDark: Bool
    let label: String
    let text: String
    let icon: IconData

    var body: some View {
        ProjectSectionCard(isDark: isDark) {
            VStack(alignment: .leading, spacing: 0) {
                ProjectSectionHeader(icon: icon, label: label, isDark: isDark)
                Spacer().frame(height: 8)
                HtmlText(text, style: TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? Color.white.withValues(alpha: 0.87) : AppColors.textPrimary,
                        height: 1.55
                    ), linkColor: isDark ? AppColors.primaryLight : AppColors.primary)
            }
        }
    }
}

/// Pratinjau milestone di Ikhtisar; seluruh kartu membuka tab Milestone.
private struct MilestonePreviewCard: View {
    let milestones: [MilestoneModel]
    let isDark: Bool
    let fmt: DateFormat
    let onOpen: () -> Void

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        let completedCount = milestones.filter { $0.isCompleted }.count
        ProjectSectionCard(isDark: isDark, onTap: onOpen) {
            VStack(alignment: .leading, spacing: 0) {
                ProjectSectionHeader(
                    icon: Icons.flag_outlined,
                    label: L10n.taskMilestone,
                    isDark: isDark,
                    trailing: AnyView(
                        HStack(spacing: 0) {
                            Text("\(completedCount)/\(milestones.count)")
                                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: glass.ink2))
                            Spacer().frame(width: 2)
                            Icon(Icons.chevron_right_rounded, size: 18, color: glass.ink2)
                        }
                    )
                )
                Spacer().frame(height: 10)
                ForEach(Array(milestones.prefix(3).enumerated()), id: \.offset) { _, m in
                    MilestonePill(milestone: m, isDark: isDark, fmt: fmt)
                }
                if milestones.count > 3 {
                    Text(L10n.projectMilestoneMoreCount(milestones.count - 3))
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: glass.textInk(AppColors.primary)))
                        .padding(.top, 4)
                }
            }
        }
    }
}

private struct MilestonePill: View {
    let milestone: MilestoneModel
    let isDark: Bool
    let fmt: DateFormat

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        let isCompleted = milestone.isCompleted
        let isOverdue = !isCompleted && milestone.endDate != nil && projectDeadlineDayDiff(milestone.endDate!) < 0
        let color = isCompleted ? glass.textInk(AppColors.success) : (isOverdue ? glass.textInk(AppColors.error) : glass.ink2)
        HStack(spacing: 0) {
            Icon(
                isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 16,
                color: color
            )
            Spacer().frame(width: 8)
            Text(milestone.milestoneTitle)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    color: isCompleted ? glass.ink2 : glass.ink,
                    decoration: isCompleted ? .lineThrough : nil,
                    decorationColor: glass.ink2
                ))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let endDate = milestone.endDate {
                Spacer().frame(width: 8)
                Text(fmt.format(endDate))
                    .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: isOverdue ? .w600 : .w400, color: isOverdue ? glass.textInk(AppColors.error) : glass.ink2))
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.bottom, 8)
    }
}

/// Avatar anggota (foto, cadangan inisial) — dipakai ubin anggota dan tumpukan di Ikhtisar.
private struct MemberAvatar: View {
    let member: ProjectMemberModel
    let size: CGFloat

    private var initials: String {
        let parts = member.name.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: " ")
        if parts.count >= 2, !parts[0].isEmpty, !parts[1].isEmpty { return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased() }
        return !member.name.isEmpty ? String(member.name.prefix(1)).uppercased() : "?"
    }

    var body: some View {
        let initialsText = Text(initials)
            .style(TextStyle(fontSize: size / 3, fontWeight: .w800, color: .white))
        Group {
            if let avatar = member.avatar, !avatar.isEmpty {
                CachedNetworkImage(imageUrl: avatar, placeholder: { initialsText }, errorWidget: { initialsText })
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                initialsText
            }
        }
        .frame(width: size, height: size)
        .background(
            Circle().fill(LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
        )
    }
}

/// Maksimal empat avatar bertumpuk + "+N" untuk sisanya.
private struct MemberAvatarStack: View {
    let members: [ProjectMemberModel]
    let isDark: Bool

    private static let size: CGFloat = 27
    private static let step: CGFloat = 20

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        let show = Array(members.prefix(4))
        let extra = members.count - show.count
        let count = show.count + (extra > 0 ? 1 : 0)
        ZStack(alignment: .topLeading) {
            ForEach(show.indices, id: \.self) { i in
                MemberAvatar(member: show[i], size: Self.size - 3)
                    .padding(1.5)
                    .overlay(Circle().strokeBorder(glass.fill, lineWidth: 1.5))
                    .offset(x: CGFloat(i) * Self.step)
            }
            if extra > 0 {
                Text("+\(extra)")
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: glass.ink2))
                    .frame(width: Self.size, height: Self.size)
                    .background(
                        ZStack {
                            Circle().fill(isDark ? Colors.white12 : AppColors.grey200)
                            Circle().strokeBorder(glass.fill, lineWidth: 1.5)
                        }
                    )
                    .offset(x: CGFloat(show.count) * Self.step)
            }
        }
        .frame(width: CGFloat(count - 1) * Self.step + Self.size, height: Self.size, alignment: .topLeading)
    }
}

private struct MembersTab: View {
    let provider: ProjectViewModel
    let isDark: Bool
    let metrics: HeaderMetrics
    let collapse: CGFloat
    let isActive: Bool
    @Environment(\.safeBottom) private var safeBottom
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    let onScroll: (CGFloat) -> Void

    var body: some View {
        let members = provider.members
        let canView = AccessRules(perm: perm, entity: entityProvider).canViewProjectMembers
        NestedTabPage(metrics: metrics, collapse: collapse, isActive: isActive, onScroll: onScroll) {
            EmptyView()
        } content: { bodyHeight in
            if !canView {
                ProjectEmptyTab(
                    icon: Icons.lock_outline_rounded,
                    label: L10n.taskMembers,
                    desc: L10n.accessDenied,
                    isDark: isDark
                )
                .frame(height: bodyHeight)
            } else if provider.isLoadingMembers {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: bodyHeight)
            } else if members.isEmpty {
                ProjectEmptyTab(
                    icon: Icons.group_add_rounded,
                    label: L10n.projectNoMembers,
                    desc: L10n.projectCollabDesc,
                    isDark: isDark
                )
                .frame(height: bodyHeight)
            } else {
                let project = provider.currentProject
                let currency = project?.currencySymbol ?? project?.currencyCode
                let glass = AppGlass.of(isDark ? .dark : .light)
                // Satu kartu untuk semua anggota (dulu satu kartu melayang per anggota).
                ProjectSectionCard(isDark: isDark, padding: EdgeInsets.fromLTRB(14, 14, 14, 4)) {
                    VStack(alignment: .leading, spacing: 0) {
                        ProjectSectionHeader(
                            icon: Icons.people_outline_rounded,
                            label: L10n.projectMemberCount(members.count),
                            isDark: isDark
                        )
                        Spacer().frame(height: 6)
                        ForEach(Array(members.enumerated()), id: \.offset) { i, member in
                            if i > 0 { FDivider(height: 1, thickness: 1, indent: 54, color: glass.sep) }
                            MemberTile(
                                member: member,
                                isDark: isDark,
                                currencySymbol: currency,
                                isAdmin: member.userId != nil && member.userId == project?.projectAdminId
                            )
                        }
                    }
                }
                .padding(EdgeInsets.fromLTRB(16, 16, 16, 40 + safeBottom))
            }
        } overlay: { _ in
            EmptyView()
        }
    }
}

private struct MemberTile: View {
    let member: ProjectMemberModel
    let isDark: Bool
    var currencySymbol: String? = nil
    var isAdmin = false

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        HStack(spacing: 0) {
            MemberAvatar(member: member, size: 42)
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Text(member.name)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: glass.ink))
                        .lineLimit(1)
                    if isAdmin {
                        Spacer().frame(width: 6)
                        Text(L10n.projectAdmin)
                            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: glass.chipInk(AppColors.primary)))
                            .fixedSize()
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1)))
                    }
                }
                if let email = member.email, !email.isEmpty {
                    Text(email)
                        .style(TextStyle(fontSize: AppFontSize.small, color: glass.ink2))
                        .lineLimit(1)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let rate = member.hourlyRate {
                Spacer().frame(width: 10)
                Text(L10n.ratePerHour("\(currencySymbol ?? "") \(numberFormatGrouped(Double(rate)))".trimmingCharacters(in: .whitespaces)))
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: glass.ink2))
                    .fixedSize()
            }
        }
        .padding(.vertical, 10)
    }
}

private struct MilestonesTab: View {
    let provider: ProjectViewModel
    let isDark: Bool
    let metrics: HeaderMetrics
    let collapse: CGFloat
    let isActive: Bool
    @Environment(\.safeBottom) private var safeBottom
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    let onScroll: (CGFloat) -> Void

    var body: some View {
        let milestones = provider.milestones
        let canView = AccessRules(perm: perm, entity: entityProvider).canViewMilestones(provider.currentProject)
        NestedTabPage(metrics: metrics, collapse: collapse, isActive: isActive, onScroll: onScroll) {
            EmptyView()
        } content: { bodyHeight in
            if !canView {
                ProjectEmptyTab(
                    icon: Icons.lock_outline_rounded,
                    label: L10n.taskMilestone,
                    desc: L10n.accessDenied,
                    isDark: isDark
                )
                .frame(height: bodyHeight)
            } else if provider.isLoadingMilestones {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: bodyHeight)
            } else if milestones.isEmpty {
                ProjectEmptyTab(
                    icon: Icons.flag_outlined,
                    label: L10n.projectNoMilestones,
                    desc: L10n.projectMilestoneDesc,
                    isDark: isDark
                )
                .frame(height: bodyHeight)
            } else {
                let completedCount = milestones.filter { $0.isCompleted }.count
                let progressRatio = Double(completedCount) / Double(milestones.count)
                // Milestone berikutnya = yang pertama belum selesai (diberi penekanan).
                let nextIndex = milestones.firstIndex { !$0.isCompleted }
                VStack(spacing: 0) {
                    MilestoneSummaryBar(
                        completedCount: completedCount,
                        total: milestones.count,
                        progressRatio: progressRatio,
                        isDark: isDark
                    )
                    Spacer().frame(height: 12)
                    // Linimasa dalam satu kartu (dulu satu kartu per milestone).
                    ProjectSectionCard(isDark: isDark, padding: EdgeInsets.fromLTRB(14, 16, 14, 2)) {
                        VStack(spacing: 0) {
                            ForEach(Array(milestones.enumerated()), id: \.offset) { i, m in
                                MilestoneTimelineItem(
                                    milestone: m,
                                    isDark: isDark,
                                    isLast: i == milestones.count - 1,
                                    isNext: i == nextIndex,
                                    currencySymbol: provider.currentProject?.currencySymbol
                                )
                            }
                        }
                    }
                }
                .padding(EdgeInsets.fromLTRB(16, 16, 16, 40 + safeBottom))
            }
        } overlay: { _ in
            EmptyView()
        }
    }
}

private struct MilestoneSummaryBar: View {
    let completedCount: Int
    let total: Int
    let progressRatio: Double
    let isDark: Bool

    var body: some View {
        ProjectSectionCard(isDark: isDark, padding: .all(14)) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text(L10n.projectMilestoneCompleted(completedCount, total))
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? Colors.white70 : AppColors.textSecondary
                        ))
                    Spacer(minLength: 0)
                    Text("\(Int((progressRatio * 100).rounded()))%")
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.success)))
                }
                Spacer().frame(height: 8)
                LinearProgressIndicator(
                    value: progressRatio,
                    color: AppColors.success,
                    backgroundColor: AppGlass.of(isDark ? .dark : .light).sep,
                    minHeight: 6,
                    borderRadius: 4
                )
            }
        }
    }
}

/// Satu baris linimasa: simpul status di kiri (tersambung garis ke baris berikutnya),
/// judul + ringkasan, lalu rentang tanggal dan biaya.
private struct MilestoneTimelineItem: View {
    let milestone: MilestoneModel
    let isDark: Bool
    let isLast: Bool
    let isNext: Bool
    var currencySymbol: String? = nil

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        let loc = L10n.languageCode == "id" ? "id_ID" : "en_US"
        let isCompleted = milestone.isCompleted
        let isOverdue = !isCompleted && milestone.endDate != nil && projectDeadlineDayDiff(milestone.endDate!) < 0
        let node = nodeStyle(glass, isCompleted: isCompleted, isOverdue: isOverdue)
        let summary = htmlToPlainText(milestone.summary)
        let dates = dateRange(full: DateFormat("d MMM yyyy", loc), short: DateFormat("d MMM", loc))
        let cost = milestone.cost.map { "\(currencySymbol ?? milestone.currencyCode ?? "") \(numberFormatGrouped($0))".trimmingCharacters(in: .whitespaces) }
        let dateColor = isOverdue ? glass.textInk(AppColors.error) : glass.ink2
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                Icon(node.icon, size: 22, color: node.color)
                if !isLast {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(glass.sep)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .frame(width: 22)
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    Text(milestone.milestoneTitle)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: isNext ? .w700 : .w600,
                            color: isCompleted ? glass.ink2 : glass.ink,
                            height: 1.35,
                            decoration: isCompleted ? .lineThrough : nil,
                            decorationColor: glass.ink2
                        ))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if isOverdue {
                        Spacer().frame(width: 8)
                        Text(L10n.projectMilestoneLate)
                            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: glass.chipInk(AppColors.error)))
                            .fixedSize()
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(AppColors.error.withValues(alpha: isDark ? 0.2 : 0.1)))
                    }
                }
                if !summary.isEmpty {
                    Text(summary)
                        .style(TextStyle(fontSize: AppFontSize.small, color: glass.ink2, height: 1.4))
                        .lineLimit(2)
                        .padding(.top, 2)
                }
                if dates != nil || cost != nil {
                    HStack(spacing: 0) {
                        HStack(spacing: 0) {
                            if let dates {
                                Icon(Icons.event_rounded, size: 12, color: dateColor)
                                Spacer().frame(width: 4)
                                Text(dates)
                                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: isOverdue ? .w600 : .w500, color: dateColor))
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if let cost {
                            Spacer().frame(width: 8)
                            Text(cost)
                                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: glass.ink))
                                .fixedSize()
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .padding(.top, 1)
            .padding(.bottom, isLast ? 14 : 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func nodeStyle(_ glass: AppGlass, isCompleted: Bool, isOverdue: Bool) -> (icon: IconData, color: Color) {
        if isCompleted { return (Icons.check_circle_rounded, glass.textInk(AppColors.success)) }
        if isOverdue { return (Icons.error_rounded, glass.textInk(AppColors.error)) }
        if isNext { return (Icons.radio_button_checked_rounded, glass.accentInk(AppColors.primary)) }
        return (Icons.radio_button_unchecked_rounded, glass.ink2)
    }

    /// "12 Okt – 22 Okt 2026"; tahun mulai ikut ditulis bila berbeda tahun.
    private func dateRange(full: DateFormat, short: DateFormat) -> String? {
        let s = milestone.startDate
        let e = milestone.endDate
        if s == nil && e == nil { return nil }
        guard let s else { return full.format(e!) }
        guard let e else { return full.format(s) }
        let a = s.year == e.year ? short.format(s) : full.format(s)
        return "\(a) – \(full.format(e))"
    }
}

private struct DiscussionTab: View {
    let isDark: Bool
    let projectId: Int
    let metrics: HeaderMetrics
    let collapse: CGFloat
    let isActive: Bool
    let onScroll: (CGFloat) -> Void

    @Environment(ProjectDiscussionViewModel.self) private var provider
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(\.safeBottom) private var safeBottom
    @State private var selectedCategoryId: Int?
    @State private var didInit = false

    private func filtered(_ all: [DiscussionModel]) -> [DiscussionModel] {
        guard let selected = selectedCategoryId else { return all }
        return all.filter { $0.category?.id == selected }
    }

    private func openCreate() {
        let isDark = isDark
        let projectId = projectId
        Task {
            await Presenter.showModalBottomSheet(isScrollControlled: true, backgroundColor: .clear) {
                DiscussionFormSheet(isDark: isDark, projectId: projectId, discussion: nil)
            }
        }
    }

    private func openEdit(_ discussion: DiscussionModel) {
        let isDark = isDark
        let projectId = projectId
        Task {
            await Presenter.showModalBottomSheet(isScrollControlled: true, backgroundColor: .clear) {
                DiscussionFormSheet(isDark: isDark, projectId: projectId, discussion: discussion)
            }
        }
    }

    private func confirmDelete(_ discussion: DiscussionModel) async {
        let isDark = isDark
        let confirmed = await Presenter.showDialog {
            DiscussionDeleteDialog(isDark: isDark)
        } as? Bool

        if confirmed != true { return }
        let (ok, err) = await provider.deleteDiscussion(projectId, discussion.id)
        if !ok {
            ScaffoldMessenger.shared.showSnackBar(
                SnackBar(backgroundColor: AppColors.errorStrong, behavior: .floating) {
                    Text(err ?? L10n.discussionErrorDelete).style(nil)
                }
            )
        }
    }

    private func openDetail(_ discussion: DiscussionModel) {
        let currentUserId = entityProvider.selectedEntity?.id
        AppRouter.shared.push(
            DiscussionDetailScreen(
                projectId: projectId,
                discussion: discussion,
                currentUserId: currentUserId,
                isDark: isDark
            )
        )
    }

    var body: some View {
        let filtered = filtered(provider.discussions)
        let categories = provider.categories
        let access = AccessRules(perm: perm, entity: entityProvider)
        let canView = access.canViewDiscussions
        let canEdit = access.canEditDiscussion
        let canDelete = access.canDeleteDiscussion
        NestedTabPage(
            metrics: metrics,
            collapse: collapse,
            isActive: isActive,
            pinnedHeight: !canView || categories.isEmpty ? 0 : 44,
            onScroll: onScroll
        ) {
            if canView {
                CategoryFilterRow(
                    categories: categories,
                    selectedId: selectedCategoryId,
                    isDark: isDark,
                    onSelected: { id in selectedCategoryId = id }
                )
            }
        } content: { bodyHeight in
            if !canView {
                ProjectEmptyTab(
                    icon: Icons.lock_outline_rounded,
                    label: L10n.projectDiscussion,
                    desc: L10n.accessDenied,
                    isDark: isDark
                )
                .frame(height: bodyHeight)
            } else if provider.isLoadingDiscussions && filtered.isEmpty {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: bodyHeight)
            } else if let error = provider.discussionError, filtered.isEmpty {
                DiscussionErrorState(message: error) {
                    Task { await provider.fetchDiscussions(projectId) }
                }
                .frame(height: bodyHeight)
            } else if filtered.isEmpty {
                ProjectEmptyTab(
                    icon: Icons.forum_outlined,
                    label: L10n.projectDiscussionEmpty,
                    desc: L10n.projectDiscussionEmptyDesc,
                    isDark: isDark
                )
                .frame(height: bodyHeight)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(filtered.enumerated()), id: \.offset) { i, discussion in
                        if i > 0 { Spacer().frame(height: 8) }
                        let onEdit: (() -> Void)? = canEdit ? { openEdit(discussion) } : nil
                        let onDelete: (() -> Void)? = canDelete ? { Task { await confirmDelete(discussion) } } : nil
                        DiscussionCard(
                            discussion: discussion,
                            isDark: isDark,
                            onTap: { openDetail(discussion) },
                            onEdit: onEdit,
                            onDelete: onDelete
                        )
                    }
                }
                .padding(EdgeInsets.fromLTRB(16, 16, 16, 96 + safeBottom))
            }
        } overlay: { hiddenBelow in
            if access.canAddDiscussion {
                DiscussionFab(onPressed: openCreate)
                    .padding(.trailing, 16)
                    .padding(.bottom, 16 + safeBottom)
                    .offset(y: hiddenBelow)
            }
        }
        .onAppear {
            guard !didInit else { return }
            didInit = true
            Task { await provider.fetchDiscussions(projectId) }
        }
    }
}

private struct DiscussionFab: View {
    let onPressed: () -> Void

    var body: some View {
        let shape = Circle()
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
    }
}

private struct DiscussionDeleteDialog: View {
    @Environment(\.modal) private var modal
    let isDark: Bool

    var body: some View {
        AlertDialogView(backgroundColor: AppGlass.of(isDark ? .dark : .light).dialog, radius: 16) {
            Text(L10n.delete)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
        } content: {
            Text(L10n.discussionDeleteConfirm)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
        } actions: {
            TextButtonView(onPressed: { modal?.pop(false) }) {
                Text(L10n.cancel).style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).ink2))
            }
            TextButtonView(onPressed: { modal?.pop(true) }) {
                Text(L10n.delete).style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.error)))
            }
        }
    }
}

private struct CategoryFilterRow: View {
    let categories: [DiscussionCategoryModel]
    let selectedId: Int?
    let isDark: Bool
    let onSelected: (Int?) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                FilterChip(
                    label: L10n.discussionAllCategories,
                    color: AppColors.primary,
                    selected: selectedId == nil,
                    isDark: isDark,
                    onTap: { onSelected(nil) }
                )
                ForEach(Array(categories.enumerated()), id: \.offset) { _, cat in
                    let isSelected = selectedId == cat.id
                    FilterChip(
                        label: cat.name,
                        color: cat.flutterColor,
                        selected: isSelected,
                        isDark: isDark,
                        onTap: { onSelected(isSelected ? nil : cat.id) }
                    )
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .frame(height: 44)
    }
}

private struct FilterChip: View {
    let label: String
    let color: Color
    let selected: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20)
        Text(label)
            .style(TextStyle(
                fontSize: AppFontSize.small,
                fontWeight: .w600,
                color: selected ? .white : (isDark ? color.withValues(alpha: 0.9) : color)
            ))
            .fixedSize()
            .padding(.horizontal, 12 + 1)
            .frame(height: 32)
            .background(shape.fill(selected ? color : color.withValues(alpha: isDark ? 0.12 : 0.1)))
            .overlay(shape.strokeBorder(selected ? color : color.withValues(alpha: 0.3), lineWidth: 1))
            .animation(.linear(duration: 0.2), value: selected)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .pressable(haptic: .selection, action: onTap)
    }
}

private struct DiscussionErrorState: View {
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
            Spacer().frame(height: 16)
            TextButtonView(
                padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 16),
                onPressed: onRetry
            ) {
                HStack(spacing: 0) {
                    Icon(Icons.refresh_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                    Spacer().frame(width: 8)
                    Text(L10n.retry).style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
                }
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DiscussionCard: View {
    let discussion: DiscussionModel
    let isDark: Bool
    let onTap: () -> Void
    let onEdit: (() -> Void)?
    let onDelete: (() -> Void)?

    var body: some View {
        GlassSurface(padding: .fromLTRB(14, 12, 10, 12), borderRadius: .circular(12)) {
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    if let category = discussion.category {
                        Text(category.name)
                            .style(TextStyle(
                                fontSize: AppFontSize.caption,
                                fontWeight: .w600,
                                color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.primary)
                            ))
                            .padding(.bottom, 4)
                    }
                    Text(discussion.title)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                        .lineLimit(2)
                    if discussion.createdAt != nil {
                        Spacer().frame(height: 4)
                        Text(AppDateFormatter.relativeFromDateTime(discussion.createdAt))
                            .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if onEdit != nil || onDelete != nil {
                    PopupMenuIconButton(
                        icon: Icons.more_vert_rounded,
                        size: 18,
                        color: isDark ? Colors.white38 : AppColors.textDisabled,
                        menuColor: AppGlass.of(isDark ? .dark : .light).menu,
                        items: {
                            var entries: [PopupMenuItemData<String>] = []
                            if onEdit != nil {
                                entries.append(PopupMenuItemData(value: "edit") {
                                    ProjectMenuEntry(
                                        icon: Icons.edit_rounded,
                                        label: L10n.discussionEditTitle,
                                        color: AppColors.primary,
                                        isDark: isDark
                                    )
                                })
                            }
                            if onDelete != nil {
                                entries.append(PopupMenuItemData(value: "delete") {
                                    ProjectMenuEntry(
                                        icon: Icons.delete_outline_rounded,
                                        label: L10n.delete,
                                        color: AppColors.error,
                                        isDark: isDark
                                    )
                                })
                            }
                            return entries
                        },
                        onSelected: { v in
                            if v == "edit" { onEdit?() }
                            if v == "delete" { onDelete?() }
                        }
                    )
                }
            }
        }
        .contentShape(Rectangle())
        .pressable(scale: true, action: onTap)
    }
}

private struct DiscussionFormSheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    @Environment(\.modal) private var modal
    @Environment(ProjectDiscussionViewModel.self) private var provider
    let isDark: Bool
    let projectId: Int
    let discussion: DiscussionModel?

    @State private var title: String
    @State private var selectedCategoryId: Int?
    @State private var isBusy = false
    @State private var error: String?

    init(isDark: Bool, projectId: Int, discussion: DiscussionModel?) {
        self.isDark = isDark
        self.projectId = projectId
        self.discussion = discussion
        _title = State(initialValue: discussion?.title ?? "")
        _selectedCategoryId = State(initialValue: discussion?.category?.id)
    }

    private var isEdit: Bool { discussion != nil }

    private func submit() async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            error = L10n.discussionValidationTitleRequired
            return
        }
        guard let categoryId = selectedCategoryId else {
            error = L10n.discussionValidationCategoryRequired
            return
        }

        isBusy = true
        error = nil

        let (ok, err): (Bool, String?)
        if let discussion {
            (ok, err) = await provider.updateDiscussion(
                projectId,
                discussion.id,
                categoryId: selectedCategoryId,
                title: trimmed
            )
        } else {
            (ok, err) = await provider.createDiscussion(
                projectId,
                categoryId: categoryId,
                title: trimmed
            )
        }

        if ok {
            modal?.pop()
        } else {
            isBusy = false
            error = err
        }
    }

    var body: some View {
        let categories = provider.categories
        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Colors.white24 : AppColors.grey200)
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 16)
            Text(isEdit ? L10n.discussionEditTitle : L10n.discussionCreateTitle)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
            Spacer().frame(height: 16)
            Text(L10n.discussionCategoryLabel)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).ink2))
            Spacer().frame(height: 8)
            if categories.isEmpty {
                Text(L10n.discussionCategoryHint)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
            } else {
                Wrap(spacing: 8, runSpacing: 8) {
                    ForEach(Array(categories.enumerated()), id: \.offset) { _, cat in
                        CategoryOptionChip(
                            category: cat,
                            selected: selectedCategoryId == cat.id,
                            isDark: isDark,
                            onTap: { selectedCategoryId = cat.id }
                        )
                    }
                }
            }
            Spacer().frame(height: 16)
            Text(L10n.discussionTitleLabel)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).ink2))
            Spacer().frame(height: 8)
            InputField(
                text: $title,
                decoration: InputDecoration(
                    hintText: L10n.discussionTitleHint,
                    hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2),
                    filled: true,
                    fillColor: isDark ? Color.white.withValues(alpha: 0.05) : AppColors.background,
                    contentPadding: .symmetric(horizontal: 14, vertical: 12),
                    border: .outline(radius: 12, color: nil, width: 0)
                ),
                style: TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary),
                textCapitalization: .sentences,
                maxLines: 2,
                minLines: 1
            )
            if let error {
                Spacer().frame(height: 8)
                Text(error)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppColors.error))
            }
            Spacer().frame(height: 20)
            SheetSubmitButton(
                isBusy: isBusy,
                label: isEdit ? L10n.save : L10n.discussionCreateTitle,
                onPressed: { Task { await submit() } }
            )
        }
        .padding(EdgeInsets.fromLTRB(20, 16, 20, 24 + safeBottom))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                .fill(AppGlass.of(isDark ? .dark : .light).sheet)
                .ignoresSafeArea(.container, edges: .bottom)
        )
        .padding(.bottom, viewInsetsBottom)
    }
}

private struct CategoryOptionChip: View {
    let category: DiscussionCategoryModel
    let selected: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let color = category.flutterColor
        let shape = RoundedRectangle(cornerRadius: 20)
        Text(category.name)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: .w600,
                color: selected ? .white : (isDark ? color.withValues(alpha: 0.9) : color)
            ))
            .fixedSize()
            .padding(.horizontal, 12 + 1)
            .padding(.vertical, 6 + 1)
            .background(shape.fill(selected ? color : color.withValues(alpha: isDark ? 0.12 : 0.1)))
            .overlay(shape.strokeBorder(selected ? color : color.withValues(alpha: 0.35), lineWidth: 1))
            .animation(.linear(duration: 0.15), value: selected)
            .contentShape(Rectangle())
            .pressable(haptic: .selection, action: onTap)
    }
}

private struct SheetSubmitButton: View {
    let isBusy: Bool
    let label: String
    let onPressed: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        Button(action: onPressed) {
            Group {
                if isBusy {
                    CircularProgressIndicator(color: .white, strokeWidth: 2, size: 20)
                } else {
                    Text(label)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600))
                }
            }
            .replaceDefaultTextStyle(TextStyle.elevatedButton.copyWith(color: .white))
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                shape
                    .fill(isBusy ? AppColors.primary.withValues(alpha: 0.5) : AppColors.primary)
                    .shadow(color: isBusy ? .clear : Color.black.opacity(0.12), radius: 1, y: 1)
            )
            .contentShape(shape)
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: .white, radius: 12))
        .disabled(isBusy)
    }
}

private struct DetailErrorScaffold: View {
    let isDark: Bool
    let message: String
    let onRetry: () -> Void

    var body: some View {
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: { EmptyView() },
                    leading: {
                        IconButtonView(
                            icon: Icons.arrow_back_ios_new_rounded,
                            size: 20,
                            color: isDark ? .white : AppColors.textPrimary
                        ) {
                            AppRouter.shared.pop()
                        }
                    }
                )
            },
            body: {
                VStack(spacing: 0) {
                    Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error)
                    Spacer().frame(height: 16)
                    Text(message)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                        .multilineTextAlignment(.center)
                    Spacer().frame(height: 16)
                    TextButtonView(onPressed: onRetry) {
                        Text(L10n.retry).style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
                    }
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        )
    }
}

private func numberFormatGrouped(_ value: Double) -> String {
    let isId = L10n.languageCode == "id"
    let decimalSep = isId ? "," : "."
    let groupSep = isId ? "." : ","
    if value.isNaN { return "NaN" }
    let sign = value.sign == .minus ? "-" : ""
    if value.isInfinite { return "\(sign)\u{221E}" }
    let number = abs(value)
    var integerPart = number.rounded(.down)
    var remainingDigits = ((number - integerPart) * 1000).rounded()
    if remainingDigits >= 1000 {
        integerPart += 1
        remainingDigits -= 1000
    }
    let digits = Array(String(format: "%.0f", integerPart))
    var result = sign
    for (i, digit) in digits.enumerated() {
        result.append(digit)
        let distanceFromEnd = digits.count - i
        if distanceFromEnd > 1 && (distanceFromEnd - 1) % 3 == 0 {
            result += groupSep
        }
    }
    let fractionPart = Int(remainingDigits)
    if fractionPart > 0 {
        var fraction = String(String(fractionPart + 1000).dropFirst())
        while fraction.hasSuffix("0") { fraction.removeLast() }
        result += decimalSep + fraction
    }
    return result
}

private func dartToStringAsFixed0(_ value: Double) -> String {
    let rounded = value.rounded(.toNearestOrAwayFromZero)
    if rounded == 0 && value.sign == .minus { return "-0" }
    return String(format: "%.0f", rounded)
}
