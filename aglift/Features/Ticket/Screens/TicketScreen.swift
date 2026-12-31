import SwiftUI

struct TicketScreen: View {
    @Environment(TicketViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var showSearch = false
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @State private var scrollOffset: CGFloat = 0
    @State private var didInit = false

    var body: some View {
        let isDark = colorScheme == .dark
        let canAdd = AccessRules(perm: perm, entity: entityProvider).canAddTicket
        let listEmpty = !provider.isLoading && provider.error == nil && provider.tickets.isEmpty
        let showFab = canAdd && !listEmpty
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { buildAppBar(isDark) },
            body: {
                TicketListBody(
                    isDark: isDark,
                    canAdd: canAdd,
                    scrollPosition: $scrollPosition,
                    onScroll: onScroll
                )
            },
            floatingActionButton: {
                if showFab {
                    TicketCreateFab { openCreate() }
                }
            }
        )
        .overlay {
            ScrollToTopButton(offset: scrollOffset, bottom: showFab ? 88 : 24) {
                withAnimation(.flutterEaseOut(0.4)) {
                    scrollPosition.scrollTo(edge: .top)
                }
            }
        }
        .onAppear {
            if !didInit {
                didInit = true
                Task { await provider.fetchTickets() }
            }
        }
    }

    private func onScroll(_ metrics: TicketScrollMetrics) {
        scrollOffset = metrics.pixels
        if metrics.pixels >= metrics.maxScrollExtent - 200 {
            Task { await provider.fetchTickets(refresh: false) }
        }
    }

    private func buildAppBar(_ isDark: Bool) -> some View {
        MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                Group {
                    if showSearch {
                        searchField(isDark)
                            .frame(maxWidth: .infinity)
                    } else {
                        Text(L10n.ticket)
                            .style(TextStyle(
                                fontSize: AppFontSize.heading,
                                fontWeight: .w700,
                                color: isDark ? .white : AppColors.textPrimary
                            ))
                    }
                }
                .padding(.trailing, 16)
                .layoutPriority(1)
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
                        searchText = ""
                        provider.setSearch("")
                    }
                }
                // Status punya baris chip sendiri, jadi lencana hanya menghitung tanggal dan urutan.
                TicketFilterButton(isDark: isDark, count: provider.filter.activeCount - (provider.filter.status != nil ? 1 : 0)) {
                    Task { await showTicketFilterSheet() }
                }
            },
            bottom: { TicketStatusChips(isDark: isDark) }
        )
    }

    private func searchField(_ isDark: Bool) -> some View {
        let scheme = MaterialScheme.of(colorScheme)
        let fieldStyle = TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary)
        let lineHeight = 15 * AppFont.ascentDescentRatio
        let vPad = max(14, (48 - lineHeight) / 2)
        return InputField(
            text: $searchText,
            decoration: InputDecoration(
                hintText: L10n.searchTicket,
                hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                contentPadding: EdgeInsets(top: vPad, leading: 16, bottom: vPad, trailing: 16),
                border: InputBorder.none,
                enabledBorder: .outline(radius: 12, color: scheme.inputBorder, width: 1),
                focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.5)
            ),
            style: fieldStyle,
            autofocus: true,
            onChanged: { v in
                provider.setSearch(v.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        )
    }

    private func openCreate() {
        AppRouter.shared.push(TicketFormScreen())
    }
}

private struct TicketCreateFab: View {
    let onPressed: () -> Void

    var body: some View {
        let shape = Circle()
        MaterialTooltip(message: L10n.ticketFormTitle) {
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
            .accessibilityLabel(Text(L10n.ticketFormTitle))
        }
    }
}

private struct TicketFilterButton: View {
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

private struct TicketScrollMetrics: Equatable {
    var pixels: CGFloat
    var maxScrollExtent: CGFloat
}

private struct TicketListBody: View {
    @Environment(TicketViewModel.self) private var provider
    @Environment(\.screenSize) private var screenSize
    @Environment(\.safeBottom) private var safeBottom
    let isDark: Bool
    let canAdd: Bool
    @Binding var scrollPosition: ScrollPosition
    let onScroll: (TicketScrollMetrics) -> Void

    @State private var viewportHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0

    var body: some View {
        let isTablet = min(screenSize.width, screenSize.height) >= 600
        Group {
            if provider.isLoading {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = provider.error, provider.tickets.isEmpty {
                TicketErrorState(message: error, isDark: isDark) {
                    Task { await provider.fetchTickets() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                CenteredRefreshIndicator(onRefresh: {
                    await Task { await provider.fetchTickets() }.value
                }) {
                    scrollView(isTablet: isTablet)
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func scrollView(isTablet: Bool) -> some View {
        ScrollView {
            if provider.tickets.isEmpty {
                VStack(spacing: 0) {
                    VStack(spacing: 0) { header }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                    TicketEmptyState(isDark: isDark)
                        .frame(maxWidth: .infinity, minHeight: max(0, viewportHeight - headerHeight))
                }
            } else {
                LazyVStack(spacing: 0) {
                    header
                    if isTablet {
                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12),
                            ],
                            spacing: 12
                        ) {
                            ForEach(Array(provider.tickets.enumerated()), id: \.offset) { _, ticket in
                                TicketCard(ticket: ticket, isDark: isDark, fixedHeight: 166)
                            }
                        }
                        .padding(EdgeInsets.fromLTRB(16, 0, 16, safeBottom + (canAdd ? 140 : 76)))
                        if provider.isLoadingMore {
                            loadMoreIndicator
                        }
                    } else if provider.filter.sort == "created_at" {
                        let groups = ticketGroupByMonth(provider.tickets)
                        ForEach(Array(groups.enumerated()), id: \.offset) { g, group in
                            TicketDateHeader(title: ticketMonthLabel(group.month), count: g < groups.count - 1 || !provider.hasMore ? group.items.count : nil, isDark: isDark)
                                .padding(.horizontal, 16)
                            ForEach(Array(group.items.enumerated()), id: \.offset) { _, ticket in
                                TicketCard(ticket: ticket, isDark: isDark)
                                    .padding(.bottom, 12)
                                    .padding(.horizontal, 16)
                            }
                        }
                        Group {
                            if provider.isLoadingMore {
                                loadMoreIndicator
                            }
                        }
                        .padding(.horizontal, 16)
                        Spacer().frame(height: safeBottom + (canAdd ? 140 : 76))
                    } else {
                        ForEach(Array(provider.tickets.enumerated()), id: \.offset) { _, ticket in
                            TicketCard(ticket: ticket, isDark: isDark)
                                .padding(.bottom, 12)
                                .padding(.horizontal, 16)
                        }
                        Group {
                            if provider.isLoadingMore {
                                loadMoreIndicator
                            }
                        }
                        .padding(.horizontal, 16)
                        Spacer().frame(height: safeBottom + (canAdd ? 140 : 76))
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scrollPosition)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .onScrollGeometryChange(for: TicketScrollMetrics.self) { geometry in
            TicketScrollMetrics(
                pixels: geometry.contentOffset.y + geometry.contentInsets.top,
                maxScrollExtent: max(
                    0,
                    geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height
                )
            )
        } action: { old, new in
            if old.pixels != new.pixels {
                onScroll(new)
            }
        }
    }

    @ViewBuilder
    private var header: some View {
        TicketActiveFilterPills(filter: provider.filter, isDark: isDark)
        Text(L10n.ticketCount(provider.total))
            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
            .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var loadMoreIndicator: some View {
        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 24)
            .padding(16)
            .frame(maxWidth: .infinity)
    }
}

private struct TicketMonthGroup {
    let month: DateTime?
    var items: [TicketModel]
}

private func ticketGroupByMonth(_ items: [TicketModel]) -> [TicketMonthGroup] {
    var groups: [TicketMonthGroup] = []
    for item in items {
        let month = item.createdAt.map { DateTime($0.year, $0.month) }
        if groups.isEmpty || groups[groups.count - 1].month != month {
            groups.append(TicketMonthGroup(month: month, items: []))
        }
        groups[groups.count - 1].items.append(item)
    }
    return groups
}

private func ticketMonthLabel(_ month: DateTime?) -> String {
    guard let month else { return "—" }
    return DateFormat("MMMM yyyy", L10n.localeIdentifier).format(month)
}

private struct TicketDateHeader: View {
    let title: String
    let count: Int?
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Text(title.uppercased())
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).textInk(kTicketAccent), letterSpacing: 0.8))
                .fixedSize()
            if let count {
                Spacer().frame(width: 8)
                Text("\(count)")
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).chipInk(kTicketAccent)))
                    .padding(.symmetric(horizontal: 6, vertical: 1))
                    .background(RoundedRectangle(cornerRadius: 20).fill(kTicketAccent.withValues(alpha: 0.12)))
            }
            Spacer().frame(width: 10)
            Rectangle()
                .fill(AppGlass.of(isDark ? .dark : .light).sep)
                .frame(height: 1)
                .frame(maxWidth: .infinity)
        }
        .padding(EdgeInsets.fromLTRB(0, 8, 0, 10))
    }
}

private struct TicketStatusChips: View {
    @Environment(TicketViewModel.self) private var provider
    let isDark: Bool

    @State private var scrollPosition = ScrollPosition(edge: .leading)

    var body: some View {
        let selected = provider.filter.status
        let showCount = !provider.isLoading && provider.error == nil
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(ticketStatusFilters().enumerated()), id: \.offset) { _, item in
                    chip(value: item.0, label: item.1, isActive: selected == item.0, count: showCount ? provider.total : nil)
                }
            }
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scrollPosition)
        .padding(EdgeInsets.fromLTRB(0, 4, 0, 10))
        .frame(height: 50)
        .onChange(of: selected) { old, new in
            if new == nil && old != nil {
                withAnimation(.flutterEaseOut(0.3)) {
                    scrollPosition.scrollTo(edge: .leading)
                }
            }
        }
    }

    private func chip(value: String?, label: String, isActive: Bool, count: Int?) -> some View {
        let color = value == nil ? AppColors.primary : ticketStatusColor(value ?? "")
        // Isi chip aktif: "Semua" = warna aksi; status = warna status yang
        // digelapkan seperlunya supaya teks putihnya terbaca.
        // Digelapkan di KEDUA tema: teks putih di atas warna status mentah hanya 1,6:1, juga di tema gelap.
        let fill = value == nil ? AppColors.primary : AppGlass.onLightGlass(color, maxLuminance: 0.18)
        let shape = RoundedRectangle(cornerRadius: 22)
        return HStack(spacing: 0) {
            if value == nil {
                Icon(Icons.apps_rounded, size: 14, color: isActive ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2)
            } else {
                Circle()
                    .fill(isActive ? Colors.white : color.withValues(alpha: 0.8))
                    .frame(width: 9.8, height: 9.8)
            }
            Spacer().frame(width: 6)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isActive ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2))
                .fixedSize()
            if isActive, let count {
                Spacer().frame(width: 4)
                Text("\(count)")
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: Colors.white))
                    .fixedSize()
                    .padding(EdgeInsets.symmetric(horizontal: 4, vertical: 1))
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.withValues(alpha: 0.20)))
            }
        }
        .frame(maxHeight: .infinity)
        .animation(.linear(duration: 0.2)) { content in
            content
                .padding(.horizontal, 14 + 1)
                .background(shape.fill(isActive ? fill : AppGlass.of(isDark ? .dark : .light).fill))
                .overlay(shape.strokeBorder(
                    isActive ? fill : AppGlass.of(isDark ? .dark : .light).sep,
                    lineWidth: 1
                ))
        }
        .contentShape(Rectangle())
        // Cip yang sudah aktif tidak mengubah apa pun: tanpa getar.
        .pressable(haptic: isActive ? nil : .selection) {
            if isActive { return }
            provider.applyFilter(provider.filter.copyWith(status: value))
        }
    }
}

private struct TicketActiveFilterPills: View {
    @Environment(TicketViewModel.self) private var provider
    let filter: TicketFilter
    let isDark: Bool

    private static func short(_ ymd: String) -> String {
        let p = ymd.components(separatedBy: "-")
        if p.count == 3, let d = Int(p[2]), let m = Int(p[1]) { return "\(d)/\(m)" }
        return ymd
    }

    private func buildPills() -> [(String, () -> Void)] {
        var pills: [(String, () -> Void)] = []
        let filter = self.filter
        let provider = self.provider

        if filter.from != nil || filter.to != nil {
            var parts: [String] = []
            if let from = filter.from { parts.append("≥ \(Self.short(from))") }
            if let to = filter.to { parts.append("≤ \(Self.short(to))") }
            pills.append((
                parts.joined(separator: "  "),
                { provider.applyFilter(filter.copyWith(from: nil, to: nil)) }
            ))
        }
        if filter.sort != "created_at" || filter.order != "desc" {
            let sortLabel: String
            switch filter.sort {
            case "subject":
                sortLabel = L10n.filterSortSubject
            case "status":
                sortLabel = L10n.filterSortStatus
            default:
                sortLabel = L10n.filterSortCreatedAt
            }
            pills.append((
                "\(sortLabel) \(filter.order == "asc" ? "↑" : "↓")",
                { provider.applyFilter(filter.copyWith(sort: "created_at", order: "desc")) }
            ))
        }
        return pills
    }

    var body: some View {
        let pills = buildPills()
        if !pills.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Array(pills.enumerated()), id: \.offset) { _, pill in
                        pillView(label: pill.0, onRemove: pill.1)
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

    private func pillView(label: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)))
            Spacer().frame(width: 4)
            Icon(Icons.close_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
        }
        .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .pressable(action: onRemove)
    }
}

private struct TicketCard: View {
    let ticket: TicketModel
    let isDark: Bool
    var fixedHeight: CGFloat? = nil

    var body: some View {
        let cardColor = AppGlass.of(isDark ? .dark : .light).fill
        let statusColor = ticketStatusColor(ticket.status)
        let borderColor = AppGlass.of(isDark ? .dark : .light).sep

        InkWell(radius: 16, onTap: {
            AppRouter.shared.push(TicketDetailScreen(ticketId: ticket.id))
        }) {
            content(statusColor: statusColor)
                .fixedSize(horizontal: false, vertical: true)
                .padding(EdgeInsets.fromLTRB(14, 12, 14, 12))
                .frame(
                    maxWidth: .infinity,
                    maxHeight: fixedHeight == nil ? nil : .infinity,
                    alignment: .topLeading
                )
                .padding(.leading, 4)
                .background(alignment: .leading) {
                    Rectangle().fill(statusColor).frame(width: 4)
                }
                .padding(1)
                .frame(height: fixedHeight)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
                .background(RoundedRectangle(cornerRadius: 16).fill(cardColor))
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func content(statusColor: Color) -> some View {
        let locale = L10n.localeIdentifier
        let subtle = AppGlass.of(isDark ? .dark : .light).ink2
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                TicketBadge(
                    label: ticketStatusLabel(ticket.status),
                    color: statusColor
                )
                Spacer().frame(width: 8)
                TicketPriorityTag(priority: ticket.priority)
                Spacer(minLength: 0)
                Text("#\(ticket.ticketNumber)")
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        fontWeight: .w700,
                        color: subtle,
                        letterSpacing: 0.2
                    ))
                    .fixedSize()
            }
            Spacer().frame(height: 10)
            Text(ticket.subject)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary,
                    height: 1.3
                ))
                .lineLimit(2)
            if ticket.type != nil || !ticket.tags.isEmpty {
                Spacer().frame(height: 10)
                TicketCardAttributes(
                    type: ticket.type,
                    tags: ticket.tags,
                    isDark: isDark
                )
            }
            Spacer().frame(height: 12)
            Rectangle()
                .fill(AppGlass.of(isDark ? .dark : .light).sep)
                .frame(height: 1)
                .padding(.bottom, 10)
            TicketMetaRowLayout(hasLeading: ticket.group != nil) {
                if let group = ticket.group {
                    TicketGroupChip(name: group.name, isDark: isDark)
                }
                HStack(spacing: 0) {
                    if let createdAt = ticket.createdAt {
                        Icon(Icons.schedule_rounded, size: 12, color: subtle)
                        Spacer().frame(width: 2)
                        Text(DateFormat("d MMM", locale).format(createdAt))
                            .style(TextStyle(fontSize: AppFontSize.caption, color: subtle))
                            .fixedSize()
                    }
                    if let creator = ticket.user {
                        Spacer().frame(width: 12)
                        TicketMiniAvatar(
                            name: creator.name,
                            size: 22,
                            imageUrl: creator.avatar
                        )
                        Spacer().frame(width: 4)
                        TicketMaxWidth(maxWidth: 72) {
                            Text(creator.name.split(separator: " ", omittingEmptySubsequences: false).first.map(String.init) ?? "")
                                .style(TextStyle(
                                    fontSize: AppFontSize.small,
                                    fontWeight: .w600,
                                    color: isDark ? Colors.white70 : AppColors.textPrimary
                                ))
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
    }
}

private struct TicketMetaRowLayout: Layout {
    let hasLeading: Bool

    private func measure(width: CGFloat?, subviews: Subviews) -> [CGSize] {
        guard let trailing = subviews.last else { return [] }
        let trailingSize = trailing.sizeThatFits(.unspecified)
        guard hasLeading, subviews.count > 1 else { return [trailingSize] }
        // Nama grup boleh memakai seluruh ruang sampai tanggal (jarak 8),
        // dulu hanya separuh ruang kosong sehingga terpotong.
        let free = max(0, (width ?? .infinity) - trailingSize.width - 8)
        let leadingSize = subviews[0].sizeThatFits(ProposedViewSize(width: free, height: nil))
        return [leadingSize, trailingSize]
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = measure(width: proposal.width, subviews: subviews)
        let height = sizes.map(\.height).max() ?? 0
        let width = proposal.width ?? sizes.reduce(0) { $0 + $1.width }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = measure(width: bounds.width, subviews: subviews)
        guard let trailing = subviews.last, let trailingSize = sizes.last else { return }
        if hasLeading && subviews.count > 1 {
            let leadingSize = sizes[0]
            subviews[0].place(
                at: CGPoint(x: bounds.minX, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(leadingSize)
            )
            trailing.place(
                at: CGPoint(x: bounds.maxX - trailingSize.width, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(trailingSize)
            )
        } else {
            trailing.place(
                at: CGPoint(x: bounds.maxX - trailingSize.width, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(trailingSize)
            )
        }
    }
}

private struct TicketPriorityTag: View {
    @Environment(\.colorScheme) private var colorScheme
    let priority: String

    var body: some View {
        let color = ticketPriorityColor(priority)
        HStack(spacing: 0) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Spacer().frame(width: 4)
            Text(ticketPriorityLabel(priority))
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(colorScheme).textInk(color)))
                .fixedSize()
        }
    }
}

private struct TicketCardAttributes: View {
    let type: TicketRefModel?
    let tags: [TicketTagModel]
    let isDark: Bool

    var body: some View {
        let maxTags = 4
        let shown = Array(tags.prefix(maxTags))
        let extra = tags.count - shown.count

        HStack(spacing: 6) {
            if let type {
                TicketTypeChip(label: type.name, isDark: isDark)
            }
            ForEach(Array(shown.enumerated()), id: \.offset) { _, t in
                TicketTagPill(label: t.tagName)
            }
            if extra > 0 {
                TicketMoreChip(count: extra, isDark: isDark)
            }
        }
        .fixedSize()
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 24)
        .clipped()
    }
}

private struct TicketTypeChip: View {
    let label: String
    let isDark: Bool

    var body: some View {
        let fg = isDark ? Colors.white70 : AppColors.textSecondary
        HStack(spacing: 0) {
            Icon(Icons.sell_rounded, size: 11, color: fg)
            Spacer().frame(width: 4)
            TicketMaxWidth(maxWidth: 120) {
                Text(label)
                    .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: fg))
                    .lineLimit(1)
            }
        }
        .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 4))
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100)
        )
    }
}

private struct TicketTagPill: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String

    var body: some View {
        TicketMaxWidth(maxWidth: 130) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: AppGlass.of(colorScheme).chipInk(kTicketAccent)))
                .lineLimit(1)
        }
        .frame(height: 24 - 2 * (4 + 1), alignment: .topLeading)
        .clipped()
        .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 4))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(kTicketAccent.withValues(alpha: 0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(kTicketAccent.withValues(alpha: 0.25), lineWidth: 1)
        )
    }
}

private struct TicketMoreChip: View {
    let count: Int
    let isDark: Bool

    var body: some View {
        Text("+\(count)")
            .style(TextStyle(
                fontSize: AppFontSize.caption,
                fontWeight: .w700,
                color: isDark ? Colors.white54 : AppColors.textSecondary
            ))
            .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 4))
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100)
            )
    }
}

private struct TicketGroupChip: View {
    let name: String
    let isDark: Bool

    var body: some View {
        let fg = isDark ? Colors.white60 : AppColors.textSecondary
        HStack(spacing: 0) {
            Icon(Icons.folder_open_rounded, size: 12, color: fg)
            Spacer().frame(width: 4)
            Text(name)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: fg))
                .lineLimit(1)
        }
        .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 4))
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isDark ? Color.white.withValues(alpha: 0.05) : AppColors.grey100)
        )
    }
}

private struct TicketEmptyState: View {
    let isDark: Bool

    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider

    var body: some View {
        VStack(spacing: 0) {
            Icon(
                Icons.confirmation_number_rounded,
                size: 36,
                color: kTicketAccent.withValues(alpha: 0.6)
            )
            .frame(width: 72, height: 72)
            .background(Circle().fill(kTicketAccent.withValues(alpha: 0.10)))
            Spacer().frame(height: 16)
            Text(L10n.ticketNoTickets)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
            Spacer().frame(height: 8)
            Text(L10n.ticketNoTicketsSubtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2, height: 1.5))
                .multilineTextAlignment(.center)
            if AccessRules(perm: perm, entity: entityProvider).canAddTicket {
                Spacer().frame(height: 20)
                HStack(spacing: 0) {
                    Icon(Icons.add_rounded, size: 18, color: .white)
                    Spacer().frame(width: 6)
                    Text(L10n.ticketCreate)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: .white))
                }
                .padding(EdgeInsets.symmetric(horizontal: 20, vertical: 10))
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(LinearGradient(
                            colors: [AppColors.primary, AppColors.primaryDark],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .boxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 12,
                            offset: .offset(0, 4)
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 24))
                .pressable {
                    AppRouter.shared.push(TicketFormScreen())
                }
            }
        }
        .padding(32)
    }
}

private struct TicketErrorState: View {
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
            TicketTextButton(onPressed: onRetry) {
                Text(L10n.retry)
                    .style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
            }
        }
        .padding(40)
    }
}
