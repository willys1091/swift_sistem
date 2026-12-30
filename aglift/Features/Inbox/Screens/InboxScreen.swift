import SwiftUI

struct InboxScreen: View {
    @Environment(InboxViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme

    @State private var didInit = false
    @State private var headerHeight: CGFloat = 0

    var body: some View {
        let isDark = colorScheme == .dark
        Group {
            if provider.isLoading {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = provider.error {
                InboxErrorState(message: error, onRetry: { Task { await provider.fetchInbox() } })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let emails = provider.unreadEmails
                CenteredRefreshIndicator(onRefresh: { await provider.fetchInbox() }) {
                    GeometryReader { proxy in
                        ScrollView {
                            VStack(spacing: 0) {
                                InboxHeader(count: emails.count, isDark: isDark)
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                                if emails.isEmpty {
                                    InboxEmptyState()
                                        .frame(maxWidth: .infinity)
                                        .frame(height: max(0, proxy.size.height - headerHeight))
                                } else {
                                    LazyVStack(spacing: 10) {
                                        ForEach(emails) { email in
                                            InboxEmailCard(
                                                email: email,
                                                isDark: isDark,
                                                onTap: { openDetail(email) }
                                            )
                                        }
                                    }
                                    .padding(EdgeInsets.fromLTRB(16, 0, 16, 100))
                                }
                            }
                        }
                        .scrollBounceBehavior(.always)
                    }
                }
            }
        }
        .onAppear {
            guard !didInit else { return }
            didInit = true
            if provider.emails.isEmpty { Task { await provider.fetchInbox() } }
        }
    }

    private func openDetail(_ email: EmailModel) {
        AppRouter.shared.push(EmailDetailScreen(email: email))
    }
}

private struct InboxHeader: View {
    let count: Int
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.inboxTitle)
                    .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                Spacer().frame(height: 2)
                Text(count == 0 ? L10n.inboxNoUnread : L10n.inboxUnreadCount(count))
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if count > 0 {
                Text("\(count)")
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: Colors.white))
                    .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 6))
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(LinearGradient(colors: [AppColors.primaryLight, AppColors.primary], startPoint: .leading, endPoint: .trailing))
                    )
            }
        }
        .padding(EdgeInsets.fromLTRB(16, 16, 16, 14))
    }
}

private struct InboxEmailCard: View {
    let email: EmailModel
    let isDark: Bool
    let onTap: () -> Void

    private func relativeTime(_ dt: DateTime) -> String {
        let diff = DateTime.now().difference(dt)
        if diff.inMinutes < 1 { return L10n.timeJustNow }
        if diff.inMinutes < 60 { return L10n.timeMinutesAgo(diff.inMinutes) }
        if diff.inHours < 24 { return L10n.timeHoursAgo(diff.inHours) }
        if diff.inDays == 1 { return L10n.yesterday }
        return L10n.timeDaysAgo(diff.inDays)
    }

    var body: some View {
        GlassSurface(
            padding: .all(16),
            borderRadius: .circular(16),
            outline: isDark ? AppColors.primaryLight.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.12)
        ) {
        HStack(alignment: .top, spacing: 0) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [AppColors.primaryLight, AppColors.primaryDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                Text(email.fromName.isNotEmpty ? email.fromName[0].uppercased() : "?")
                    .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: Colors.white))
            }
            .frame(width: 44, height: 44)
            Spacer().frame(width: 12)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Text(email.fromName)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer().frame(width: 8)
                    Text(relativeTime(email.receivedAt))
                        .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                        .fixedSize()
                }
                Spacer().frame(height: 2)

                Text(email.subject)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white.withValues(alpha: 0.85) : AppColors.textPrimary))
                    .lineLimit(1)
                Spacer().frame(height: 4)

                Text(email.preview)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2, height: 1.4))
                    .lineLimit(2)

                if email.attachments.isNotEmpty {
                    Spacer().frame(height: 8)
                    HStack(spacing: 0) {
                        Icon(Icons.attach_file_rounded, size: 12, color: AppGlass.of(isDark ? .dark : .light).ink2)
                        Spacer().frame(width: 4)
                        Text("\(email.attachments.count) lampiran")
                            .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(width: 10)
            Circle()
                .fill(AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                .frame(width: 8, height: 8)
                .padding(.top, 4)
        }
        }
        .contentShape(Rectangle())
        .pressable(scale: true) { onTap() }
    }
}

private struct InboxEmptyState: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(AppColors.primary.withValues(alpha: 0.08))
                Icon(Icons.mark_email_read_rounded, size: 38, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
            }
            .frame(width: 80, height: 80)
            Spacer().frame(height: 16)
            Text("Inbox Kosong")
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w600, color: AppColors.textPrimary))
            Spacer().frame(height: 6)
            Text("Semua email sudah dibaca.")
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct InboxErrorState: View {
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
                    Text("Coba Lagi")
                        .style(TextStyle(color: AppGlass.of(colorScheme).textInk(AppColors.primary)))
                }
            }
            .frame(minHeight: 48)
        }
        .padding(32)
    }
}
