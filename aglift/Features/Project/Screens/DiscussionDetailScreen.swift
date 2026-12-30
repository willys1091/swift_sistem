import SwiftUI

struct DiscussionDetailScreen: View {
    @Environment(ProjectDiscussionViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    let projectId: Int
    let discussion: DiscussionModel
    var currentUserId: Int? = nil
    let isDark: Bool

    @State private var replyText = ""
    @FocusState private var focused: Bool
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @State private var editingReplyId: Int?
    @State private var editingReplyOwnerName: String?
    @State private var editingReplyBody: String?
    @State private var didInit = false

    private func startEditing(_ reply: DiscussionReplyModel) {
        editingReplyId = reply.id
        editingReplyOwnerName = reply.user?.name
        editingReplyBody = reply.body
        replyText = htmlToPlainText(reply.body)
        focused = true
    }

    private func cancelEditing() {
        editingReplyId = nil
        editingReplyOwnerName = nil
        replyText = ""
        focused = false
    }

    private func submitReply() async {
        let body = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.isEmpty { return }

        replyText = ""
        let editId = editingReplyId
        let mounted = AppRouter.shared.mountedCheck()

        if let editId {
            editingReplyId = nil
            editingReplyOwnerName = nil
            let (ok, err) = await provider.updateReply(
                projectId,
                discussion.id,
                editId,
                editedHtml(editingReplyBody, body)
            )
            if !ok && mounted() { showError(err ?? L10n.discussionErrorUpdateReply) }
        } else {
            let (ok, err) = await provider.createReply(
                projectId,
                discussion.id,
                body
            )
            if !ok && mounted() {
                showError(err ?? L10n.discussionErrorSendReply)
            } else if ok {
                scrollToBottom()
            }
        }
    }

    private func confirmDeleteReply(_ reply: DiscussionReplyModel) async {
        let isDark = isDark
        let mounted = AppRouter.shared.mountedCheck()
        let confirmed = await Presenter.showDialog {
            DeleteReplyDialog(isDark: isDark)
        } as? Bool

        if confirmed != true || !mounted() { return }
        let errorMsg = L10n.discussionErrorDeleteReply
        let (ok, err) = await provider.deleteReply(
            projectId,
            discussion.id,
            reply.id
        )
        if !ok && mounted() { showError(err ?? errorMsg) }
    }

    private func scrollToBottom() {
        DispatchQueue.main.async {
            if provider.repliesFor(discussion.id).isEmpty { return }
            withAnimation(.flutterEaseOut(0.3)) {
                scrollPosition.scrollTo(edge: .bottom)
            }
        }
    }

    private func showError(_ message: String) {
        ScaffoldMessenger.shared.showSnackBar(
            SnackBar(backgroundColor: AppColors.errorStrong, behavior: .floating) {
                Text(message).style(nil)
            }
        )
    }

    var body: some View {
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: {
                        VStack(alignment: .leading, spacing: 0) {
                            if let category = discussion.category {
                                Text(category.name)
                                    .style(TextStyle(
                                        fontSize: AppFontSize.caption,
                                        fontWeight: .w500,
                                        color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.primary)
                                    ))
                            }
                            Text(discussion.title)
                                .style(TextStyle(
                                    fontSize: AppFontSize.title,
                                    fontWeight: .w700,
                                    color: isDark ? .white : AppColors.textPrimary
                                ))
                                .lineLimit(1)
                        }
                        .padding(.trailing, 16)
                    },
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
                    repliesBody
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if AccessRules(perm: perm, entity: entityProvider).canAddDiscussion || editingReplyId != nil {
                        BottomBar(
                            text: $replyText,
                            focus: $focused,
                            isDark: isDark,
                            isEditing: editingReplyId != nil,
                            editingName: editingReplyOwnerName,
                            onCancel: cancelEditing,
                            onSubmit: { Task { await submitReply() } }
                        )
                    }
                }
            }
        )
        .onAppear {
            guard !didInit else { return }
            didInit = true
            Task { await provider.fetchReplies(projectId, discussion.id) }
        }
    }

    @ViewBuilder
    private var repliesBody: some View {
        let isLoading = provider.isLoadingReplies(discussion.id)
        let replies = provider.repliesFor(discussion.id)
        let access = AccessRules(perm: perm, entity: entityProvider)

        if isLoading && replies.isEmpty {
            CircularProgressIndicator(color: AppColors.primary)
        } else if replies.isEmpty, let replyError = provider.replyError {
            RepliesErrorState(message: replyError) {
                Task { await provider.fetchReplies(projectId, discussion.id) }
            }
        } else if replies.isEmpty {
            EmptyReplies(isDark: isDark)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(replies.enumerated()), id: \.offset) { _, reply in
                        let authorId = reply.user?.id
                        let onEdit: (() -> Void)? = access.canEditDiscussionReply(authorId)
                            ? { startEditing(reply) }
                            : nil
                        let onDelete: (() -> Void)? = access.canDeleteDiscussionReply(authorId)
                            ? { Task { await confirmDeleteReply(reply) } }
                            : nil
                        ReplyCard(
                            reply: reply,
                            isDark: isDark,
                            onEdit: onEdit,
                            onDelete: onDelete
                        )
                    }
                }
                .padding(EdgeInsets.fromLTRB(16, 16, 16, 8))
            }
            .scrollPosition($scrollPosition)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.never)
        }
    }
}

private struct RepliesErrorState: View {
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

private struct DeleteReplyDialog: View {
    @Environment(\.modal) private var modal
    let isDark: Bool

    var body: some View {
        AlertDialogView(backgroundColor: AppGlass.of(isDark ? .dark : .light).dialog, radius: 16) {
            Text(L10n.discussionReplyDelete)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
        } content: {
            Text(L10n.discussionReplyDeleteConfirm)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    color: AppGlass.of(isDark ? .dark : .light).ink2
                ))
        } actions: {
            TextButtonView(onPressed: { modal?.pop(false) }) {
                Text(L10n.cancel)
                    .style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).ink2))
            }
            TextButtonView(onPressed: { modal?.pop(true) }) {
                Text(L10n.delete)
                    .style(TextStyle(color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.error)))
            }
        }
    }
}

private struct EmptyReplies: View {
    let isDark: Bool

    var body: some View {
        VStack(spacing: 0) {
            Icon(
                Icons.chat_bubble_outline_rounded,
                size: 48,
                color: isDark ? Colors.white24 : AppColors.grey200
            )
            Spacer().frame(height: 16)
            Text(L10n.discussionNoReplies)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w600,
                    color: isDark ? Colors.white54 : AppColors.textSecondary
                ))
            Spacer().frame(height: 6)
            Text(L10n.discussionNoRepliesDesc)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    color: AppGlass.of(isDark ? .dark : .light).ink2
                ))
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}

private struct ReplyCard: View {
    let reply: DiscussionReplyModel
    let isDark: Bool
    let onEdit: (() -> Void)?
    let onDelete: (() -> Void)?

    private var initials: String { reply.user?.initials ?? "?" }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ReplyAvatar(initials: initials)
            Spacer().frame(width: 10)
            GlassSurface(padding: .fromLTRB(12, 10, 12, 10), width: .infinity, borderRadius: .circular(12)) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(reply.user?.name ?? L10n.discussionUnknownUser)
                                .style(TextStyle(
                                    fontSize: AppFontSize.body,
                                    fontWeight: .w600,
                                    color: isDark ? .white : AppColors.textPrimary
                                ))
                            if reply.createdAt != nil {
                                Text(AppDateFormatter.relativeFromDateTime(reply.createdAt))
                                    .style(TextStyle(
                                        fontSize: AppFontSize.caption,
                                        color: AppGlass.of(isDark ? .dark : .light).ink2
                                    ))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if onEdit != nil || onDelete != nil {
                            ReplyMenu(
                                isDark: isDark,
                                onEdit: onEdit,
                                onDelete: onDelete
                            )
                        }
                    }
                    Spacer().frame(height: 4)
                    HtmlText(reply.body, style: TextStyle(
                            fontSize: AppFontSize.body,
                            color: isDark ? Color.white.withValues(alpha: 0.85) : AppColors.textPrimary,
                            height: 1.5
                        ))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.bottom, 12)
    }
}

private struct ReplyAvatar: View {
    let initials: String

    var body: some View {
        Text(initials)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: .w800,
                color: .white
            ))
            .frame(width: 36, height: 36)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }
}

private struct ReplyMenu: View {
    let isDark: Bool
    let onEdit: (() -> Void)?
    let onDelete: (() -> Void)?

    @State private var frame: CGRect = .zero

    var body: some View {
        IconButtonView(
            icon: Icons.more_horiz_rounded,
            size: 18,
            color: isDark ? Colors.white38 : AppColors.textDisabled,
            padding: 0,
            tooltip: MaterialLocalizations.showMenuTooltip
        ) {
            Task {
                var items: [PopupMenuItemData<String>] = []
                if onEdit != nil {
                    items.append(PopupMenuItemData(value: "edit") {
                        ReplyMenuEntry(
                            icon: Icons.edit_rounded,
                            iconColor: AppColors.primary,
                            label: L10n.discussionReplyEdit,
                            isDark: isDark
                        )
                    })
                }
                if onDelete != nil {
                    items.append(PopupMenuItemData(value: "delete") {
                        ReplyMenuEntry(
                            icon: Icons.delete_outline_rounded,
                            iconColor: AppColors.error,
                            label: L10n.discussionReplyDelete,
                            isDark: isDark
                        )
                    })
                }
                let value = await PopupMenu.show(
                    anchor: frame,
                    items: items,
                    color: AppGlass.of(isDark ? .dark : .light).menu,
                    radius: 12,
                    minWidth: 140,
                    maxWidth: .infinity
                )
                if let v = value {
                    if v == "edit" { onEdit?() }
                    if v == "delete" { onDelete?() }
                }
            }
        }
        .readGlobalFrame($frame)
    }
}

private struct ReplyMenuEntry: View {
    let icon: IconData
    let iconColor: Color
    let label: String
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Icon(icon, size: 16, color: AppGlass.of(isDark ? .dark : .light).accentInk(iconColor))
            Spacer().frame(width: 10)
            Text(label)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? .white : AppColors.textPrimary
                ))
        }
    }
}

private struct BottomBar: View {
    @Environment(ProjectDiscussionViewModel.self) private var provider
    @Binding var text: String
    var focus: FocusState<Bool>.Binding
    let isDark: Bool
    let isEditing: Bool
    let editingName: String?
    let onCancel: () -> Void
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if isEditing {
                HStack(spacing: 0) {
                    Icon(Icons.edit_rounded, size: 13, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                    Spacer().frame(width: 6)
                    Text("\(L10n.discussionReplyEdit): \(editingName ?? "")")
                        .style(TextStyle(
                            fontSize: AppFontSize.small,
                            fontWeight: .w500,
                            color: AppGlass.of(isDark ? .dark : .light).textInk(AppColors.primary)
                        ))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    IconButtonView(
                        icon: Icons.close_rounded,
                        size: 16,
                        color: AppGlass.of(isDark ? .dark : .light).ink2,
                        padding: 0,
                        tooltip: L10n.cancel,
                        onPressed: onCancel
                    )
                }
                .padding(.bottom, 2)
            }
            HStack(alignment: .bottom, spacing: 0) {
                InputField(
                    text: $text,
                    decoration: InputDecoration(
                        hintText: L10n.discussionReplyHint,
                        hintStyle: TextStyle(
                            fontSize: AppFontSize.body,
                            color: AppGlass.of(isDark ? .dark : .light).ink2
                        ),
                        filled: true,
                        fillColor: isDark ? Color.white.withValues(alpha: 0.05) : AppColors.background,
                        contentPadding: .symmetric(horizontal: 16, vertical: 10),
                        border: .outline(radius: 20, color: nil, width: 0),
                        isDense: true
                    ),
                    style: TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? .white : AppColors.textPrimary
                    ),
                    textInputAction: .newline,
                    maxLines: 4,
                    minLines: 1,
                    focus: focus
                )
                .frame(maxWidth: .infinity)
                Spacer().frame(width: 8)
                SendButton(isBusy: provider.isBusy, onSubmit: onSubmit)
            }
        }
        .padding(EdgeInsets.fromLTRB(12, 8, 12, 8))
        .background(
            GlassSurface(
                borderRadius: .zero,
                fill: AppGlass.of(isDark ? .dark : .light).sheet,
                blur: 24,
                elevated: false
            ) {
                Color.clear
            }
            .ignoresSafeArea(.container, edges: .bottom)
        )
    }
}

private struct SendButton: View {
    let isBusy: Bool
    let onSubmit: () -> Void

    var body: some View {
        ZStack {
            if isBusy {
                CircularProgressIndicator(color: .white, strokeWidth: 2, size: 20)
            } else {
                Icon(Icons.send_rounded, size: 18, color: .white)
            }
        }
        .frame(width: 40, height: 40)
        .background(
            Circle().fill(isBusy ? AppColors.primary.withValues(alpha: 0.5) : AppColors.primary)
        )
        .contentShape(Circle())
        .pressable(enabled: !isBusy) { onSubmit() }
    }
}
