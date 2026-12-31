import SwiftUI

struct SettlementScreen: View {
    @Environment(SettlementViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var showSearch = false
    @State private var didInit = false

    var body: some View {
        let isDark = colorScheme == .dark
        let emptyStateCreates = provider.items.isEmpty && provider.status == nil && provider.search.isEmpty
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { appBar(isDark) },
            body: {
                VStack(spacing: 0) {
                    SettlementStatusFilterBar(isDark: isDark)
                    SettlementListBody(isDark: isDark, onOpen: openDetail, onCreate: { Task { await openCreate() } })
                        .frame(maxHeight: .infinity)
                }
            },
            floatingActionButton: {
                if !emptyStateCreates {
                    SettlementFab {
                        Task { await openCreate() }
                    }
                }
            }
        )
        .onAppear {
            if !didInit {
                didInit = true
                Task { await provider.fetchSettlements() }
            }
        }
    }

    private func appBar(_ isDark: Bool) -> some View {
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white70 : AppColors.textSecondary
        return MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                Group {
                    if showSearch {
                        InputField(
                            text: $searchText,
                            decoration: InputDecoration(
                                hintText: L10n.settlementSearchHint,
                                hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                                border: InputBorder.none
                            ),
                            style: TextStyle(fontSize: AppFontSize.body, color: fg),
                            textInputAction: .search,
                            autofocus: true,
                            onSubmitted: { v in provider.setSearch(v.trimmingCharacters(in: .whitespacesAndNewlines)) }
                        )
                    } else {
                        Text(L10n.financeSettlement)
                            .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: fg))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)
            },
            leading: {
                IconButtonView(icon: Icons.arrow_back_ios_new_rounded, size: 20, color: fg, tooltip: L10n.back) {
                    AppRouter.shared.pop()
                }
            },
            actions: {
                IconButtonView(
                    icon: showSearch ? Icons.close_rounded : Icons.search_rounded,
                    color: muted,
                    tooltip: showSearch ? L10n.close : L10n.search
                ) {
                    showSearch.toggle()
                    if !showSearch {
                        searchText = ""
                        provider.setSearch("")
                    }
                }
            }
        )
    }

    private func openCreate() async {
        guard let created = await showSettlementAdvancePicker() else { return }
        openDetail(created)
    }

    private func openDetail(_ settlement: SettlementModel) {
        AppRouter.shared.push(SettlementDetailScreen(settlementId: settlement.id))
    }
}

private struct SettlementStatusFilterBar: View {
    @Environment(SettlementViewModel.self) private var provider
    let isDark: Bool

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(settlementStatusFilters().enumerated()), id: \.offset) { _, filter in
                    let (value, label) = filter
                    let active = value == provider.status
                    Text(label)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: active ? .w700 : .w500,
                            color: active ? .white : (isDark ? Colors.white70 : AppColors.textSecondary)
                        ))
                        .padding(.horizontal, 14)
                        .padding(1)
                        .frame(maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 20).fill(active ? AppColors.primary : (AppGlass.of(isDark ? .dark : .light).fill)))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(
                            active ? AppColors.primary : (AppGlass.of(isDark ? .dark : .light).sep),
                            lineWidth: 1
                        ))
                        .animation(.easeOut(duration: 0.18), value: active)
                        .contentShape(Rectangle())
                        // Cip yang sudah aktif tidak mengubah apa pun: tanpa getar.
                        .pressable(haptic: active ? nil : .selection) { provider.setStatus(value) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(EdgeInsets.fromLTRB(16, 4, 16, 6))
        }
        .scrollIndicators(.hidden)
        .frame(height: 46)
    }
}

private struct SettlementScrollMetrics: Equatable {
    var pixels: CGFloat
    var maxScrollExtent: CGFloat
}

private struct SettlementListBody: View {
    @Environment(SettlementViewModel.self) private var provider
    @Environment(\.safeBottom) private var safeBottom
    let isDark: Bool
    let onOpen: (SettlementModel) -> Void
    let onCreate: () -> Void

    @State private var viewportHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0

    var body: some View {
        Group {
            if provider.isLoading && provider.items.isEmpty {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = provider.error, provider.items.isEmpty {
                SettlementEmptyState(icon: Icons.cloud_off_rounded, title: error) {
                    SettlementRetryButton { Task { await provider.fetchSettlements() } }
                }
            } else {
                CenteredRefreshIndicator(onRefresh: {
                    await Task { await provider.fetchSettlements() }.value
                }) {
                    scrollView
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private var countLabel: some View {
        Text(L10n.settlementCount(provider.total))
            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
            .padding(EdgeInsets.fromLTRB(16, 4, 16, 8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scrollView: some View {
        let filtered = provider.status != nil || !provider.search.isEmpty
        return ScrollView {
            if provider.items.isEmpty {
                VStack(spacing: 0) {
                    countLabel
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                    SettlementEmptyState(
                        icon: Icons.fact_check_rounded,
                        title: filtered ? L10n.settlementEmptyFiltered : L10n.settlementEmpty,
                        message: filtered ? nil : L10n.settlementEmptyHint
                    ) {
                        if !filtered {
                            ElevatedButtonView(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppGlass.labelOn(isDark ? .dark : .light, AppColors.primary)
                                    ?? MaterialScheme.of(isDark ? .dark : .light).onPrimary,
                                minHeight: 40,
                                padding: EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20),
                                fullWidth: false,
                                elevation: 0,
                                onPressed: onCreate
                            ) {
                                HStack(spacing: 0) {
                                    Icon(Icons.add_rounded, size: 18)
                                    Spacer().frame(width: 8)
                                    Text(L10n.settlementNew).style(TextStyle.labelLarge)
                                }
                            }
                        }
                    }
                    .frame(minHeight: max(0, viewportHeight - headerHeight))
                }
            } else {
                LazyVStack(spacing: 0) {
                    countLabel
                    let groups = settlementGroupByMonth(provider.items)
                    ForEach(Array(groups.enumerated()), id: \.offset) { g, group in
                        SettlementDateHeader(title: settlementMonthLabel(group.month), count: g < groups.count - 1 || !provider.hasMore ? group.items.count : nil, isDark: isDark)
                            .padding(.horizontal, 16)
                        ForEach(Array(group.items.enumerated()), id: \.element.id) { i, item in
                            if i > 0 {
                                Spacer().frame(height: 10)
                            }
                            SettlementCard(settlement: item) { onOpen(item) }
                                .padding(.horizontal, 16)
                        }
                        Spacer().frame(height: 10)
                    }
                    if provider.isLoadingMore {
                        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 22)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                    }
                    Spacer().frame(height: 88 + safeBottom)
                }
            }
        }
        .scrollIndicators(.hidden)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .onScrollGeometryChange(for: SettlementScrollMetrics.self) { geometry in
            SettlementScrollMetrics(
                pixels: geometry.contentOffset.y + geometry.contentInsets.top,
                maxScrollExtent: max(0, geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height)
            )
        } action: { old, new in
            if old.pixels != new.pixels, new.pixels >= new.maxScrollExtent - 200 {
                Task { await provider.fetchSettlements(refresh: false) }
            }
        }
    }
}

private struct SettlementCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let settlement: SettlementModel
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        GlassSurface(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
            borderRadius: .circular(14),
            onTap: onTap
        ) {
            HStack(spacing: 0) {
                Icon(Icons.fact_check_rounded, size: 21, color: AppGlass.of(colorScheme).accentInk(kSettlementAccent))
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(kSettlementAccent.withValues(alpha: isDark ? 0.2 : 0.1)))
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Text(settlement.code)
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer().frame(width: 8)
                        SettlementStatusPill(status: settlement.status)
                    }
                    Spacer().frame(height: 6)
                    HStack(spacing: 0) {
                        Text(L10n.settlementCreatedOn(settlementDate(settlement.createdAt)))
                            .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(settlementMoney(settlement.price))
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                    }
                }
            }
        }
    }
}

private struct SettlementMonthGroup {
    let month: DateTime?
    var items: [SettlementModel]
}

private func settlementGroupByMonth(_ items: [SettlementModel]) -> [SettlementMonthGroup] {
    var groups: [SettlementMonthGroup] = []
    for item in items {
        let month = item.createdAt.map { DateTime($0.year, $0.month) }
        if groups.isEmpty || groups[groups.count - 1].month != month {
            groups.append(SettlementMonthGroup(month: month, items: []))
        }
        groups[groups.count - 1].items.append(item)
    }
    return groups
}

private func settlementMonthLabel(_ month: DateTime?) -> String {
    guard let month else { return "—" }
    return DateFormat("MMMM yyyy", L10n.localeIdentifier).format(month)
}

private struct SettlementDateHeader: View {
    let title: String
    let count: Int?
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Text(title.uppercased())
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).textInk(kSettlementAccent), letterSpacing: 0.8))
                .fixedSize()
            if let count {
                Spacer().frame(width: 8)
                Text("\(count)")
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).chipInk(kSettlementAccent)))
                    .padding(.symmetric(horizontal: 6, vertical: 1))
                    .background(RoundedRectangle(cornerRadius: 20).fill(kSettlementAccent.withValues(alpha: 0.12)))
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

private struct SettlementFab: View {
    let onPressed: () -> Void

    var body: some View {
        let shape = Circle()
        MaterialTooltip(message: L10n.settlementNew) {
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
            .accessibilityLabel(Text(L10n.settlementNew))
        }
    }
}
