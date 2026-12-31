import SwiftUI

struct NotificationScreen: View {
    @Environment(NotificationViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme
    @State private var didInit = false

    var body: some View {
        let isDark = colorScheme == .dark
        let unavailable = provider.unavailable
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { appBar(isDark, unavailable: unavailable) },
            body: {
                if unavailable {
                    SettlementEmptyState(
                        icon: Icons.notifications_off_rounded,
                        title: L10n.notificationsLoadFailed,
                        message: L10n.notificationsUnavailable,
                        color: AppColors.primary
                    )
                    .ignoresSafeArea(.container, edges: .bottom)
                } else {
                    VStack(spacing: 0) {
                        NotificationReadFilterBar(isDark: isDark)
                        NotificationListBody(isDark: isDark, onRefresh: refresh)
                            .frame(maxHeight: .infinity)
                    }
                }
            }
        )
        .onAppear {
            if !didInit {
                didInit = true
                if provider.unreadOnly {
                    provider.setUnreadOnly(false)
                } else {
                    Task { await provider.fetchNotifications() }
                }
                Task { await provider.fetchUnreadCount() }
            }
        }
    }

    private func appBar(_ isDark: Bool, unavailable: Bool) -> some View {
        let fg = isDark ? Color.white : AppColors.textPrimary
        let canMarkAll = provider.hasUnread && !provider.isMarkingAll
        return MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                Text(L10n.notificationsTitle)
                    .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: fg))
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
                        icon: Icons.done_all_rounded,
                        color: AppGlass.of(colorScheme).accentInk(AppColors.primary),
                        tooltip: L10n.notificationsMarkAllRead,
                        onPressed: canMarkAll ? { Task { await markAllRead() } } : nil
                    )
                    Spacer().frame(width: 4)
                }
            }
        )
    }

    private func refresh() async {
        async let list: Void = provider.fetchNotifications()
        async let count: Void = provider.fetchUnreadCount()
        _ = await (list, count)
    }

    private func markAllRead() async {
        let mounted = AppRouter.shared.mountedCheck()
        let ok = await provider.markAllRead()
        guard mounted(), !ok else { return }
        CustomSnackbar.show(message: L10n.notificationsMarkAllFailed, type: .error)
    }
}

private struct NotificationReadFilterBar: View {
    @Environment(NotificationViewModel.self) private var provider
    let isDark: Bool

    var body: some View {
        let unreadCount = provider.unreadCount
        let unreadLabel: String = {
            guard let unreadCount, unreadCount > 0 else { return L10n.notificationsFilterUnread }
            return "\(L10n.notificationsFilterUnread) (\(unreadCount > 99 ? "99+" : String(unreadCount)))"
        }()
        let filters: [(Bool, String)] = [(false, L10n.all), (true, unreadLabel)]
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(filters.enumerated()), id: \.offset) { _, filter in
                    let (value, label) = filter
                    let active = value == provider.unreadOnly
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
                                .fill(active ? AppColors.primary : AppGlass.of(isDark ? .dark : .light).fill)
                                .animation(.linear(duration: 0.18), value: active)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(
                                    active ? AppColors.primary : AppGlass.of(isDark ? .dark : .light).sep,
                                    lineWidth: 1
                                )
                                .animation(.linear(duration: 0.18), value: active)
                        )
                        .contentShape(Rectangle())
                        // Cip yang sudah aktif tidak mengubah apa pun: tanpa getar.
                        .pressable(haptic: active ? nil : .selection) { provider.setUnreadOnly(value) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
                }
            }
            // Jarak atas 10 = jarak bawah (6 + 4 dari label jumlah); tinggi chip tetap 36.
            .padding(EdgeInsets.fromLTRB(16, 10, 16, 6))
        }
        .scrollIndicators(.hidden)
        .frame(height: 52)
    }
}

private struct NotificationScrollMetrics: Equatable {
    var pixels: CGFloat
    var maxScrollExtent: CGFloat
}

private struct NotificationListBody: View {
    @Environment(NotificationViewModel.self) private var provider
    @Environment(\.safeBottom) private var safeBottom
    let isDark: Bool
    let onRefresh: () async -> Void

    @State private var viewportHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0

    var body: some View {
        Group {
            if provider.isLoading && provider.items.isEmpty {
                CircularProgressIndicator(color: AppColors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = provider.error, provider.items.isEmpty {
                SettlementEmptyState(icon: Icons.cloud_off_rounded, title: L10n.notificationsLoadFailed, message: error, color: AppColors.primary) {
                    TextButtonView(
                        foregroundColor: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary),
                        padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 16),
                        onPressed: { Task { await provider.fetchNotifications() } }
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
                    await Task { await onRefresh() }.value
                }) {
                    scrollView
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private var countLabel: some View {
        Text(L10n.notificationsCount(provider.total))
            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
            .padding(EdgeInsets.fromLTRB(16, 4, 16, 8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scrollView: some View {
        let unreadOnly = provider.unreadOnly
        return ScrollView {
            if provider.items.isEmpty {
                VStack(spacing: 0) {
                    countLabel
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                    SettlementEmptyState(
                        icon: unreadOnly ? Icons.done_all_rounded : Icons.notifications_none_rounded,
                        title: unreadOnly ? L10n.notificationsEmptyUnread : L10n.notificationsEmpty,
                        message: unreadOnly ? L10n.notificationsEmptyUnreadHint : L10n.notificationsEmptyHint,
                        color: AppColors.primary
                    )
                    .frame(minHeight: max(0, viewportHeight - headerHeight))
                }
            } else {
                LazyVStack(spacing: 0) {
                    countLabel
                    ForEach(Array(notificationGroupByDay(provider.items).enumerated()), id: \.offset) { _, group in
                        NotificationDateHeader(title: notificationDayLabel(group.day), count: group.items.count, isDark: isDark)
                            .padding(.horizontal, 16)
                        ForEach(Array(group.items.enumerated()), id: \.element.id) { i, item in
                            if i > 0 {
                                Spacer().frame(height: 10)
                            }
                            NotificationTile(notification: item, onTap: {
                                Task { await openNotification(item) }
                            })
                            .padding(.horizontal, 16)
                        }
                        Spacer().frame(height: 10)
                    }
                    if provider.isLoadingMore {
                        CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 22)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                    }
                    Spacer().frame(height: 16 + safeBottom)
                }
            }
        }
        .scrollIndicators(.hidden)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .onScrollGeometryChange(for: NotificationScrollMetrics.self) { geometry in
            NotificationScrollMetrics(
                pixels: geometry.contentOffset.y + geometry.contentInsets.top,
                maxScrollExtent: max(0, geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height)
            )
        } action: { old, new in
            if old.pixels != new.pixels, new.pixels >= new.maxScrollExtent - 200 {
                Task { await provider.fetchNotifications(refresh: false) }
            }
        }
    }
}

private struct NotificationDayGroup {
    let day: DateTime?
    var items: [NotificationModel]
}

private func notificationGroupByDay(_ items: [NotificationModel]) -> [NotificationDayGroup] {
    var groups: [NotificationDayGroup] = []
    for item in items {
        let day = item.createdAt.map { DateTime($0.year, $0.month, $0.day) }
        if groups.isEmpty || groups[groups.count - 1].day != day {
            groups.append(NotificationDayGroup(day: day, items: []))
        }
        groups[groups.count - 1].items.append(item)
    }
    return groups
}

private func notificationDayLabel(_ day: DateTime?) -> String {
    guard let day else { return "—" }
    let now = DateTime.now()
    let today = DateTime(now.year, now.month, now.day)
    let diff = today.difference(day).inDays
    if diff == 0 { return L10n.sectionToday }
    if diff == 1 { return L10n.yesterday }
    return DateFormat(day.year == now.year ? "EEEE, d MMMM" : "EEEE, d MMMM yyyy", L10n.localeIdentifier).format(day)
}

private struct NotificationDateHeader: View {
    let title: String
    let count: Int
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Text(title.uppercased())
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary), letterSpacing: 0.8))
                .fixedSize()
            Spacer().frame(width: 8)
            Text("\(count)")
                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary)))
                .padding(.symmetric(horizontal: 6, vertical: 1))
                .background(RoundedRectangle(cornerRadius: 20).fill(AppColors.primary.withValues(alpha: 0.12)))
            Spacer().frame(width: 10)
            Rectangle()
                .fill(AppGlass.of(isDark ? .dark : .light).sep)
                .frame(height: 1)
                .frame(maxWidth: .infinity)
        }
        .padding(EdgeInsets.fromLTRB(0, 8, 0, 10))
    }
}
