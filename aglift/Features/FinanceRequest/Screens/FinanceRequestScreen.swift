import SwiftUI

struct FinanceRequestScreen: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var showSearch = false
    @State private var didInit = false

    var body: some View {
        let isDark = colorScheme == .dark
        let kind = provider.kind
        let canAdd = !perm.isInitialized || perm.can(kind.addPermission)
        let unavailable = provider.unavailable
        let emptyStateCreates = provider.items.isEmpty && provider.status == nil && provider.search.isEmpty
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { appBar(isDark, kind: kind, canAdd: canAdd, unavailable: unavailable) },
            body: {
                if unavailable {
                    SettlementEmptyState(
                        icon: kind.icon,
                        title: L10n.financeModuleComingSoon,
                        message: L10n.financeRequestUnavailable,
                        color: kind.accent
                    )
                    .ignoresSafeArea(.container, edges: .bottom)
                } else {
                    VStack(spacing: 0) {
                        FinanceRequestStatusFilterBar(isDark: isDark)
                        FinanceRequestList(
                            onOpen: openDetail,
                            onCreate: canAdd ? { Task { await openCreate() } } : nil
                        )
                        .frame(maxHeight: .infinity)
                    }
                }
            },
            floatingActionButton: {
                if !(unavailable || !canAdd || emptyStateCreates) {
                    FinanceRequestFab(label: L10n.financeRequestNew(kind.title), color: AppColors.primary) {
                        Task { await openCreate() }
                    }
                }
            }
        )
        .onAppear {
            if !didInit {
                didInit = true
                Task { await provider.fetchList() }
            }
        }
    }

    private func appBar(_ isDark: Bool, kind: FinanceRequestKind, canAdd: Bool, unavailable: Bool) -> some View {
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
                                hintText: L10n.financeRequestSearchHint,
                                hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                                border: InputBorder.none
                            ),
                            style: TextStyle(fontSize: AppFontSize.body, color: fg),
                            textInputAction: .search,
                            autofocus: true,
                            onSubmitted: { v in provider.setSearch(v.trimmingCharacters(in: .whitespacesAndNewlines)) }
                        )
                    } else {
                        Text(kind.title)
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
                if !unavailable {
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
            }
        )
    }

    private func openCreate() async {
        await openFinanceRequestCreate(provider.kind)
    }

    private func openDetail(_ item: FinanceRequestModel) {
        Task { await openFinanceRequestDetail(item.kind, id: item.id) }
    }
}

private struct FinanceRequestStatusFilterBar: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    let isDark: Bool

    var body: some View {
        let selected = provider.status
        let accent = AppColors.primary
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(settlementStatusFilters().enumerated()), id: \.offset) { _, filter in
                    let (value, label) = filter
                    let active = value == selected
                    Text(label)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: active ? .w700 : .w500,
                            color: active ? .white : (isDark ? Colors.white70 : AppColors.textSecondary)
                        ))
                        .padding(.horizontal, 14)
                        .padding(1)
                        .frame(maxHeight: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 20)
                                .fill(active ? accent : (AppGlass.of(isDark ? .dark : .light).fill))
                                .animation(.linear(duration: 0.18), value: active)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(
                                    active ? accent : (AppGlass.of(isDark ? .dark : .light).sep),
                                    lineWidth: 1
                                )
                                .animation(.linear(duration: 0.18), value: active)
                        )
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

private struct FinanceRequestScrollMetrics: Equatable {
    var pixels: CGFloat
    var maxScrollExtent: CGFloat
}

private struct FinanceRequestList: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.safeBottom) private var safeBottom
    let onOpen: (FinanceRequestModel) -> Void
    let onCreate: (() -> Void)?

    @State private var viewportHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0

    var body: some View {
        let kind = provider.kind
        Group {
            if provider.isLoading && provider.items.isEmpty {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = provider.error, provider.items.isEmpty {
                SettlementEmptyState(icon: Icons.cloud_off_rounded, title: error, color: kind.accent) {
                    TextButtonView(
                        foregroundColor: AppGlass.of(colorScheme).accentInk(AppColors.primary),
                        padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 16),
                        onPressed: { Task { await provider.fetchList() } }
                    ) {
                        HStack(spacing: 0) {
                            Icon(Icons.refresh_rounded, size: 18)
                            Spacer().frame(width: 8)
                            Text(L10n.retry).style(nil)
                        }
                    }
                }
            } else {
                CenteredRefreshIndicator(onRefresh: {
                    await Task { await provider.fetchList() }.value
                }) {
                    scrollView(kind)
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private var countLabel: some View {
        Text(L10n.financeRequestCount(provider.total))
            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
            .padding(EdgeInsets.fromLTRB(16, 4, 16, 8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func emptyState(_ kind: FinanceRequestKind, filtered: Bool, showCreate: Bool) -> some View {
        let title = filtered ? L10n.financeRequestEmptyFiltered : L10n.financeRequestEmpty(kind.title)
        if showCreate, let onCreate {
            SettlementEmptyState(icon: kind.icon, title: title, message: L10n.financeRequestEmptyHint, color: kind.accent) {
                FinanceRequestFilledIconButton(
                    icon: Icons.add_rounded,
                    label: L10n.financeRequestNew(kind.title),
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppGlass.labelOn(colorScheme, AppColors.primary),
                    onPressed: onCreate
                )
            }
        } else {
            SettlementEmptyState(icon: kind.icon, title: title, color: kind.accent)
        }
    }

    private func scrollView(_ kind: FinanceRequestKind) -> some View {
        let filtered = provider.status != nil || !provider.search.isEmpty
        let showCreate = !(filtered || onCreate == nil)
        return ScrollView {
            if provider.items.isEmpty {
                VStack(spacing: 0) {
                    countLabel
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                    emptyState(kind, filtered: filtered, showCreate: showCreate)
                        .frame(minHeight: max(0, viewportHeight - headerHeight))
                }
            } else {
                LazyVStack(spacing: 0) {
                    countLabel
                    let groups = financeGroupByMonth(provider.items)
                    ForEach(Array(groups.enumerated()), id: \.offset) { g, group in
                        FinanceRequestDateHeader(title: financeMonthLabel(group.month), count: g < groups.count - 1 || !provider.hasMore ? group.items.count : nil, color: kind.accent)
                            .padding(.horizontal, 16)
                        ForEach(Array(group.items.enumerated()), id: \.element.id) { i, item in
                            if i > 0 {
                                Spacer().frame(height: 10)
                            }
                            FinanceRequestCard(item: item) { onOpen(item) }
                                .padding(.horizontal, 16)
                        }
                        Spacer().frame(height: 10)
                    }
                    if provider.isLoadingMore {
                        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 22)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 16)
                    }
                    Spacer().frame(height: 88 + safeBottom)
                }
            }
        }
        .scrollIndicators(.hidden)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .onScrollGeometryChange(for: FinanceRequestScrollMetrics.self) { geometry in
            FinanceRequestScrollMetrics(
                pixels: geometry.contentOffset.y + geometry.contentInsets.top,
                maxScrollExtent: max(0, geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height)
            )
        } action: { old, new in
            if old.pixels != new.pixels, new.pixels >= new.maxScrollExtent - 200 {
                Task { await provider.fetchList(refresh: false) }
            }
        }
    }
}

private struct FinanceRequestFilledIconButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let label: String
    let backgroundColor: Color
    var foregroundColor: Color? = nil
    let onPressed: () -> Void

    var body: some View {
        let fg = foregroundColor ?? MaterialScheme.of(colorScheme).onPrimary
        Button {
            onPressed()
        } label: {
            HStack(spacing: 8) {
                Icon(icon, size: 18)
                Text(label).style(nil)
            }
            .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
            .iconTheme(color: fg, size: 18)
            .padding(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 24))
            .frame(minWidth: 64, minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 12).fill(backgroundColor))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: 12))
        .frame(minWidth: 48, minHeight: 48)
    }
}

private struct FinanceMonthGroup {
    let month: DateTime?
    var items: [FinanceRequestModel]
}

private func financeGroupByMonth(_ items: [FinanceRequestModel]) -> [FinanceMonthGroup] {
    var groups: [FinanceMonthGroup] = []
    for item in items {
        let month = item.createdAt.map { DateTime($0.year, $0.month) }
        if groups.isEmpty || groups[groups.count - 1].month != month {
            groups.append(FinanceMonthGroup(month: month, items: []))
        }
        groups[groups.count - 1].items.append(item)
    }
    return groups
}

private func financeMonthLabel(_ month: DateTime?) -> String {
    guard let month else { return "—" }
    return DateFormat("MMMM yyyy", L10n.localeIdentifier).format(month)
}

private struct FinanceRequestDateHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let count: Int?
    let color: Color

    var body: some View {
        HStack(spacing: 0) {
            Text(title.uppercased())
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(colorScheme).textInk(color), letterSpacing: 0.8))
                .fixedSize()
            if let count {
                Spacer().frame(width: 8)
                Text("\(count)")
                    .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(color)))
                    .padding(.symmetric(horizontal: 6, vertical: 1))
                    .background(RoundedRectangle(cornerRadius: 20).fill(color.withValues(alpha: 0.12)))
            }
            Spacer().frame(width: 10)
            Rectangle()
                .fill(AppGlass.of(colorScheme).sep)
                .frame(height: 1)
                .frame(maxWidth: .infinity)
        }
        .padding(EdgeInsets.fromLTRB(0, 8, 0, 10))
    }
}

private struct FinanceRequestFab: View {
    let label: String
    let color: Color
    let onPressed: () -> Void

    var body: some View {
        let shape = Circle()
        MaterialTooltip(message: label) {
            Button(action: onPressed) {
                Icon(Icons.add_rounded, size: 24, color: .white)
                    .frame(width: 56, height: 56)
                    .background(
                        shape
                            .fill(color)
                            .shadow(color: Color.black.withValues(alpha: 0.2), radius: 2.5, x: 0, y: 1.5)
                            .shadow(color: Color.black.withValues(alpha: 0.12), radius: 4, x: 0, y: 3)
                    )
                    .contentShape(shape)
            }
            .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: .white, radius: 28))
            .accessibilityLabel(Text(label))
        }
    }
}

private struct FinanceRequestCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: FinanceRequestModel
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        let accent = item.kind.accent
        GlassSurface(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
            borderRadius: .circular(14),
            onTap: onTap
        ) {
            HStack(spacing: 0) {
                Icon(item.kind.icon, size: 21, color: AppGlass.of(colorScheme).accentInk(accent))
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(accent.withValues(alpha: isDark ? 0.2 : 0.1)))
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Text(item.displayTitle)
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer().frame(width: 8)
                        SettlementStatusPill(status: item.status)
                    }
                    Spacer().frame(height: 6)
                    HStack(spacing: 0) {
                        HStack(spacing: 0) {
                            if let createdAt = item.createdAt {
                                Text(DateFormat("d MMM", L10n.localeIdentifier).format(createdAt))
                                    .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                            Text(item.createdAt == nil ? item.code : " · \(item.code)")
                                .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer().frame(width: 8)
                        Text(financeMoney(item.price, symbol: item.currencySymbol))
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: fg))
                    }
                }
            }
        }
    }
}
