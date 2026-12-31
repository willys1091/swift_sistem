import SwiftUI

struct TicketDetailScreen: View {
    let ticketId: Int
    var initialReplyText: String? = nil

    @Environment(TicketViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.colorScheme) private var colorScheme
    @State private var replyText = ""
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @State private var didInit = false

    init(ticketId: Int, initialReplyText: String? = nil) {
        self.ticketId = ticketId
        self.initialReplyText = initialReplyText
        if let initialReplyText, !initialReplyText.isEmpty {
            _replyText = State(initialValue: initialReplyText)
        }
    }

    private func sendReply() async {
        let text = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            Fluttertoast.showToast(
                msg: L10n.ticketReplyEmptyValidation,
                backgroundColor: AppColors.errorStrong,
                textColor: .white
            )
            return
        }
        ticketUnfocus()
        let mounted = AppRouter.shared.mountedCheck()
        let (ok, err) = await provider.addReply(ticketId, text)
        guard mounted() else { return }
        if ok {
            replyText = ""
            scrollToBottom()
        } else {
            Fluttertoast.showToast(
                msg: err ?? L10n.ticketReplyFailed,
                backgroundColor: AppColors.errorStrong,
                textColor: .white
            )
        }
    }

    private func scrollToBottom() {
        DispatchQueue.main.async {
            withAnimation(.flutterEaseOut(0.3)) {
                scrollPosition.scrollTo(edge: .bottom)
            }
        }
    }

    private func editReply(_ reply: TicketReplyModel) async {
        let mounted = AppRouter.shared.mountedCheck()
        let result = await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            topRadius: 0
        ) {
            EditReplySheet(initialText: htmlToPlainText(reply.message))
        } as? String

        guard let result, !result.isEmpty, result != htmlToPlainText(reply.message), mounted() else { return }
        let (ok, err) = await provider.updateReply(ticketId, reply.id, editedHtml(reply.message, result))
        guard mounted() else { return }
        Fluttertoast.showToast(
            msg: ok ? L10n.ticketReplyUpdated : (err ?? L10n.ticketReplyFailed),
            backgroundColor: ok ? AppColors.successStrong : AppColors.errorStrong,
            textColor: .white
        )
    }

    private func deleteReply(_ reply: TicketReplyModel) async {
        let isDark = colorScheme == .dark
        let mounted = AppRouter.shared.mountedCheck()
        let confirm = await Presenter.showDialog {
            DeleteReplyDialog(isDark: isDark)
        } as? Bool
        if confirm != true || !mounted() { return }
        let (ok, err) = await provider.deleteReply(ticketId, reply.id)
        guard mounted() else { return }
        Fluttertoast.showToast(
            msg: ok ? L10n.ticketReplyDeleted : (err ?? L10n.ticketReplyFailed),
            backgroundColor: ok ? AppColors.successStrong : AppColors.errorStrong,
            textColor: .white
        )
    }

    private func openEdit() async {
        guard let ticket = provider.currentTicket else { return }
        await AppRouter.shared.pushForResult(TicketFormScreen(ticket: ticket))
    }

    private func changeStatus(_ ticket: TicketModel) async {
        let isDark = colorScheme == .dark
        let mounted = AppRouter.shared.mountedCheck()
        let picked = await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            topRadius: 0
        ) {
            ChangeStatusSheet(ticket: ticket, isDark: isDark)
        } as? String

        guard let picked, picked != ticket.status, mounted() else { return }
        let (ok, err) = await provider.updateTicketStatus(ticket.id, picked)
        guard mounted() else { return }
        Fluttertoast.showToast(
            msg: ok ? L10n.ticketStatusUpdated : (err ?? L10n.ticketStatusUpdateFailed),
            backgroundColor: ok ? AppColors.successStrong : AppColors.errorStrong,
            textColor: .white
        )
    }

    var body: some View {
        let isDark = colorScheme == .dark
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { buildAppBar(isDark) },
            body: { buildBody(isDark) }
        )
        .onAppear {
            if !didInit {
                didInit = true
                Task { await provider.fetchTicketDetail(ticketId) }
            }
        }
    }

    private func buildAppBar(_ isDark: Bool) -> some View {
        MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                Text(L10n.ticketDetailTitle)
                    .style(TextStyle(
                        fontSize: AppFontSize.heading,
                        fontWeight: .w700,
                        color: isDark ? .white : AppColors.textPrimary
                    ))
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
                if provider.currentTicket.map({ AccessRules(perm: perm, entity: entityProvider).canEditTicket($0) }) ?? true {
                    IconButtonView(
                        icon: Icons.edit_rounded,
                        size: 20,
                        color: isDark ? Colors.white70 : AppColors.textSecondary,
                        tooltip: L10n.ticketFormEditTitle
                    ) {
                        Task { await openEdit() }
                    }
                }
            }
        )
    }

    @ViewBuilder
    private func buildBody(_ isDark: Bool) -> some View {
        if provider.isLoadingDetail {
            CircularProgressIndicator(color: AppColors.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let detailError = provider.detailError, provider.currentTicket == nil {
            CenteredMessage(
                icon: Icons.error_outline_rounded,
                color: AppColors.error,
                message: detailError
            )
        } else if let ticket = provider.currentTicket {
            let access = AccessRules(perm: perm, entity: entityProvider)
            let onTapStatus: (() -> Void)? = access.canEditTicket(ticket)
                ? { Task { await changeStatus(ticket) } }
                : nil
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        TicketInfoCard(
                            ticket: ticket,
                            isDark: isDark,
                            onTapStatus: onTapStatus
                        )
                        Spacer().frame(height: 12)
                        TagsSection(provider: provider, isDark: isDark)
                        Spacer().frame(height: 20)
                        RepliesSection(
                            provider: provider,
                            isDark: isDark,
                            currentUserId: provider.currentUserId,
                            onEdit: { reply in Task { await editReply(reply) } },
                            onDelete: { reply in Task { await deleteReply(reply) } }
                        )
                    }
                    .padding(EdgeInsets.fromLTRB(16, 8, 16, 16))
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.never)
                .scrollPosition($scrollPosition)
                .frame(maxHeight: .infinity)
                if access.canReplyTicket {
                    ReplyComposer(
                        text: $replyText,
                        isDark: isDark,
                        isSending: provider.isSendingReply,
                        onSend: { Task { await sendReply() } }
                    )
                }
            }
        } else {
            CenteredMessage(
                icon: Icons.confirmation_number_outlined,
                color: AppColors.textDisabled,
                message: L10n.ticketLoadFailed
            )
        }
    }
}

private struct DeleteReplyDialog: View {
    @Environment(\.modal) private var modal
    let isDark: Bool

    var body: some View {
        AlertDialogView(backgroundColor: AppGlass.of(isDark ? .dark : .light).dialog, radius: 16) {
            Text(L10n.ticketReplyDelete)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
        } content: {
            Text(L10n.ticketReplyDeleteConfirm)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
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

private struct ChangeStatusSheet: View {
    @Environment(\.modal) private var modal
    @Environment(\.screenPadding) private var screenPadding
    let ticket: TicketModel
    let isDark: Bool

    private static let statuses = [
        "open",
        "pending",
        "on progress",
        "review",
        "approved",
        "rejected",
        "resolved",
        "closed",
    ]

    var body: some View {
        let current = ticket.status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(spacing: 0) {
            Spacer().frame(height: 12)
            TicketSheetHandle(isDark: isDark)
            Spacer().frame(height: 14)
            Text(L10n.ticketChangeStatus)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
            Spacer().frame(height: 8)
            ForEach(Self.statuses, id: \.self) { s in
                let selected = s == current
                let color = ticketStatusColor(s)
                if selected {
                    TicketListTile(
                        onTap: { modal?.pop(s) },
                        leading: { dot(color) },
                        title: { title(s, selected: selected, color: color) },
                        trailing: {
                            Icon(Icons.check_circle_rounded, size: 18, color: color)
                        }
                    )
                } else {
                    TicketListTile(
                        onTap: { modal?.pop(s) },
                        leading: { dot(color) },
                        title: { title(s, selected: selected, color: color) }
                    )
                }
            }
            Spacer().frame(height: screenPadding.bottom + 8)
        }
        .frame(maxWidth: .infinity)
        .background(
            GlassSurface(borderRadius: .vertical(top: 20), fill: AppGlass.of(isDark ? .dark : .light).sheet, blur: 30, elevated: false) {
                Color.clear
            }
        )
    }

    private func dot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 12, height: 12)
    }

    private func title(_ s: String, selected: Bool, color: Color) -> some View {
        Text(ticketStatusLabel(s))
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: selected ? .w700 : .w500,
                color: selected
                    ? color
                    : (isDark ? .white : AppColors.textPrimary)
            ))
    }
}

private struct EditReplySheet: View {
    @Environment(\.safeBottom) private var safeBottom
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var text: String
    @State private var submitted = false

    init(initialText: String) {
        _text = State(initialValue: initialText)
    }

    private func submit() {
        if submitted { return }
        submitted = true
        ticketUnfocus()
        modal?.pop(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            TicketSheetHandle(isDark: isDark)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: 16)
            Text(L10n.ticketReplyEdit)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary
                ))
            Spacer().frame(height: 14)
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: L10n.ticketReplyHint,
                    filled: true,
                    fillColor: isDark ? AppColors.darkBg : AppColors.grey100,
                    border: .outline(radius: 12, color: nil, width: 0)
                ),
                style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? .white : AppColors.textPrimary
                ),
                maxLines: 5,
                minLines: 1,
                autofocus: true
            )
            Spacer().frame(height: 16)
            TicketElevatedButton(
                backgroundColor: AppColors.primary,
                foregroundColor: .white,
                verticalPadding: 14,
                radius: 12,
                onPressed: submit
            ) {
                Text(L10n.save)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
            }
        }
        .padding(EdgeInsets.fromLTRB(20, 12, 20, 24 + safeBottom))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            GlassSurface(borderRadius: .vertical(top: 20), fill: AppGlass.of(colorScheme).sheet, blur: 30, elevated: false) {
                Color.clear
            }
        )
        .padding(.bottom, viewInsetsBottom)
    }
}

private struct TicketInfoCard: View {
    let ticket: TicketModel
    let isDark: Bool
    let onTapStatus: (() -> Void)?

    var body: some View {
        let locale = L10n.localeIdentifier
        let statusColor = ticketStatusColor(ticket.status)
        let statusInk = AppGlass.of(isDark ? .dark : .light).chipInk(statusColor)

        GlassSurface(padding: .all(16), borderRadius: .circular(16)) {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                TicketBadge(
                    label: "#\(ticket.ticketNumber)",
                    color: kTicketAccent
                )
                Spacer().frame(width: 6)
                HStack(spacing: 0) {
                    Text(ticketStatusLabel(ticket.status))
                        .style(TextStyle(
                            fontSize: AppFontSize.micro,
                            fontWeight: .w700,
                            color: statusInk,
                            letterSpacing: 0.3
                        ))
                    if onTapStatus != nil {
                        Spacer().frame(width: 2)
                        Icon(Icons.expand_more_rounded, size: 13, color: statusInk)
                    }
                }
                .padding(EdgeInsets.symmetric(horizontal: 6, vertical: 2))
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(statusColor.withValues(alpha: 0.12))
                )
                .contentShape(Rectangle())
                .pressable(enabled: onTapStatus != nil) { onTapStatus?() }
                Spacer().frame(width: 6)
                TicketBadge(
                    label: ticketPriorityLabel(ticket.priority),
                    color: ticketPriorityColor(ticket.priority),
                    icon: Icons.flag_rounded
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 12)
            Text(ticket.subject)
                .style(TextStyle(
                    fontSize: AppFontSize.heading,
                    fontWeight: .w700,
                    color: isDark ? .white : AppColors.textPrimary,
                    height: 1.35
                ))
            Spacer().frame(height: 16)
            FDivider(height: 1, color: isDark ? Colors.white12 : AppColors.grey200)
            Spacer().frame(height: 12)
            if let group = ticket.group {
                InfoRow(
                    icon: Icons.groups_rounded,
                    label: L10n.ticketGroup,
                    value: group.name,
                    isDark: isDark
                )
            }
            InfoRow(
                icon: Icons.support_agent_rounded,
                label: L10n.ticketAgent,
                value: ticket.agent?.name ?? L10n.ticketNoAgent,
                isDark: isDark,
                muted: ticket.agent == nil
            )
            if let type = ticket.type {
                InfoRow(
                    icon: Icons.category_rounded,
                    label: L10n.ticketType,
                    value: type.name,
                    isDark: isDark
                )
            }
            if let channel = ticket.channel {
                InfoRow(
                    icon: Icons.hub_rounded,
                    label: L10n.ticketChannel,
                    value: channel.name,
                    isDark: isDark
                )
            }
            if let user = ticket.user {
                InfoRow(
                    icon: Icons.person_rounded,
                    label: L10n.ticketRequester,
                    value: user.name,
                    isDark: isDark
                )
            }
            if let createdAt = ticket.createdAt {
                InfoRow(
                    icon: Icons.schedule_rounded,
                    label: L10n.ticketCreatedAt,
                    value: DateFormat("d MMM yyyy, HH:mm", locale).format(createdAt),
                    isDark: isDark
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct InfoRow: View {
    let icon: IconData
    let label: String
    let value: String
    let isDark: Bool
    var muted = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Icon(icon, size: 16, color: AppGlass.of(isDark ? .dark : .light).ink2)
            Spacer().frame(width: 10)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                .frame(width: 76, alignment: .leading)
            Text(value)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: muted
                        ? AppGlass.of(isDark ? .dark : .light).ink2
                        : (isDark ? .white : AppColors.textPrimary),
                    italic: muted
                ))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6)
    }
}

private struct TagsSection: View {
    let provider: TicketViewModel
    let isDark: Bool

    var body: some View {
        let tags = provider.ticketTags

        if !provider.isLoadingTags && tags.isEmpty {
            EmptyView()
        } else {
            GlassSurface(padding: EdgeInsets.fromLTRB(16, 12, 16, 14), width: .infinity, borderRadius: .circular(16)) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Icon(Icons.local_offer_rounded, size: 15, color: AppGlass.of(isDark ? .dark : .light).ink2)
                    Spacer().frame(width: 6)
                    Text(L10n.ticketTags)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w700,
                            color: isDark ? Colors.white70 : AppColors.textSecondary
                        ))
                }
                Spacer().frame(height: 10)
                if provider.isLoadingTags && tags.isEmpty {
                    CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 20)
                } else {
                    Wrap(spacing: 8, runSpacing: 8) {
                        ForEach(Array(tags.enumerated()), id: \.offset) { _, t in
                            TagChip(label: t.tagName)
                        }
                    }
                }
            }
            }
        }
    }
}

private struct TagChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(colorScheme).chipInk(kTicketAccent)))
            .padding(EdgeInsets.symmetric(horizontal: 10, vertical: 4))
            .padding(1)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(kTicketAccent.withValues(alpha: 0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(kTicketAccent.withValues(alpha: 0.30), lineWidth: 1)
            )
    }
}

private struct RepliesSection: View {
    let provider: TicketViewModel
    let isDark: Bool
    let currentUserId: Int?
    let onEdit: (TicketReplyModel) -> Void
    let onDelete: (TicketReplyModel) -> Void

    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider

    var body: some View {
        let access = AccessRules(perm: perm, entity: entityProvider)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(L10n.ticketReplies)
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark ? .white : AppColors.textPrimary
                    ))
                Spacer().frame(width: 8)
                if !provider.replies.isEmpty {
                    Text("\(provider.replies.count)")
                        .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: (isDark ? AppGlass.dark.sheetChipInk(kTicketAccent) : AppGlass.onLightGlass(kTicketAccent, maxLuminance: 0.10))))
                        .padding(EdgeInsets.symmetric(horizontal: 8, vertical: 2))
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(kTicketAccent.withValues(alpha: 0.12))
                        )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 12)
            if provider.isLoadingReplies && provider.replies.isEmpty {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 22)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else if provider.replies.isEmpty {
                RepliesEmpty(isDark: isDark)
            } else {
                ForEach(Array(provider.replies.enumerated()), id: \.offset) { _, r in
                    let replyEdit: (() -> Void)? = access.canEditTicketReply(r.user?.id) ? { onEdit(r) } : nil
                    let replyDelete: (() -> Void)? = access.canDeleteTicketReply(r.user?.id) ? { onDelete(r) } : nil
                    ReplyBubble(
                        reply: r,
                        isDark: isDark,
                        isMine: currentUserId != nil && r.user?.id == currentUserId,
                        onEdit: replyEdit,
                        onDelete: replyDelete
                    )
                }
            }
        }
    }
}

private struct RepliesEmpty: View {
    let isDark: Bool

    var body: some View {
        VStack(spacing: 0) {
            Icon(
                Icons.forum_outlined,
                size: 34,
                color: AppColors.textDisabled.withValues(alpha: 0.7)
            )
            Spacer().frame(height: 10)
            Text(L10n.ticketRepliesEmpty)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: .w700,
                    color: isDark ? Colors.white70 : AppColors.textSecondary
                ))
            Spacer().frame(height: 4)
            Text(L10n.ticketRepliesEmptyDesc)
                .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2, height: 1.4))
                .multilineTextAlignment(.center)
        }
        .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 28))
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(isDark ? Color.white.withValues(alpha: 0.03) : AppColors.grey100)
        )
    }
}

private struct ReplyBubble: View {
    @Environment(\.screenSize) private var screenSize
    @Environment(\.colorScheme) private var colorScheme
    let reply: TicketReplyModel
    let isDark: Bool
    let isMine: Bool
    let onEdit: (() -> Void)?
    let onDelete: (() -> Void)?

    private var isEdited: Bool {
        guard let c = reply.createdAt, let u = reply.updatedAt else { return false }
        return u.difference(c).inSeconds > 2
    }

    var body: some View {
        let locale = L10n.localeIdentifier
        let name = reply.user?.name ?? "?"
        let maxBubbleWidth = screenSize.width * 0.72

        let bubbleColor = isMine
            ? AppColors.primary
            : (AppGlass.of(colorScheme).fill)
        let textColor = isMine
            ? Color.white
            : (isDark ? Colors.white70 : AppColors.textPrimary)
        let nameColor = isMine
            ? Color.white
            : (isDark ? Color.white : AppColors.textPrimary)
        let metaColor = isMine ? Color.white.withValues(alpha: 0.8) : AppGlass.of(colorScheme).ink2
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 14,
            bottomLeadingRadius: isMine ? 14 : 4,
            bottomTrailingRadius: isMine ? 4 : 14,
            topTrailingRadius: 14
        )

        let bubble = TicketMaxWidth(maxWidth: maxBubbleWidth) {
            VStack(alignment: .leading, spacing: 0) {
                if !isMine {
                    Text(name)
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: nameColor))
                    Spacer().frame(height: 2)
                }
                // Gelembung sendiri berisi biru aksen: tautan biru tidak terlihat di atasnya.
                HtmlText(reply.message, style: TextStyle(fontSize: AppFontSize.body, color: textColor, height: 1.4), linkColor: isMine ? .white : nil)
                if let createdAt = reply.createdAt {
                    Spacer().frame(height: 4)
                    Text(
                        isEdited
                            ? "\(DateFormat("d MMM, HH:mm", locale).format(createdAt))  ·  \(L10n.ticketReplyEdited)"
                            : DateFormat("d MMM, HH:mm", locale).format(createdAt)
                    )
                    .style(TextStyle(fontSize: AppFontSize.micro, color: metaColor, italic: isEdited))
                }
            }
            .padding(EdgeInsets.fromLTRB(12, 8, 12, 10))
            .padding(isMine ? 0 : 1)
            .background(shape.fill(bubbleColor))
            .overlay {
                if !isMine {
                    shape.strokeBorder(
                        AppGlass.of(colorScheme).sep,
                        lineWidth: 1
                    )
                }
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                Task { await showActions() }
            },
            isEnabled: onEdit != nil || onDelete != nil
        )

        HStack(alignment: .bottom, spacing: 0) {
            if !isMine {
                TicketMiniAvatar(name: name, size: 30, imageUrl: reply.user?.avatar)
                Spacer().frame(width: 8)
            }
            if isMine && (onEdit != nil || onDelete != nil) {
                ReplyMoreButton(isDark: isDark) {
                    Task { await showActions() }
                }
                Spacer().frame(width: 2)
            }
            bubble
            if isMine {
                Spacer().frame(width: 8)
                TicketMiniAvatar(name: name, size: 30, imageUrl: reply.user?.avatar)
            }
        }
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
        .padding(.bottom, 12)
    }

    private func showActions() async {
        let isDark = colorScheme == .dark
        let canEdit = onEdit != nil
        let canDelete = onDelete != nil
        let action = await Presenter.showModalBottomSheet(
            backgroundColor: .clear,
            topRadius: 0
        ) {
            ReplyActionsSheet(isDark: isDark, canEdit: canEdit, canDelete: canDelete)
        } as? String

        if action == "edit" { onEdit?() }
        if action == "delete" { onDelete?() }
    }
}

private struct ReplyActionsSheet: View {
    @Environment(\.modal) private var modal
    @Environment(\.screenPadding) private var screenPadding
    let isDark: Bool
    let canEdit: Bool
    let canDelete: Bool

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 12)
            TicketSheetHandle(isDark: isDark)
            Spacer().frame(height: 8)
            if canEdit {
                TicketListTile(
                    onTap: { modal?.pop("edit") },
                    leading: {
                        Icon(Icons.edit_rounded, size: 20, color: AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary))
                    },
                    title: {
                        Text(L10n.ticketReplyEdit).style(nil)
                    }
                )
            }
            if canDelete {
                TicketListTile(
                    onTap: { modal?.pop("delete") },
                    leading: {
                        Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.error)
                    },
                    title: {
                        Text(L10n.ticketReplyDelete).style(nil)
                    }
                )
            }
        }
        .padding(.bottom, screenPadding.bottom)
        .frame(maxWidth: .infinity)
        .background(
            GlassSurface(borderRadius: .vertical(top: 20), fill: AppGlass.of(isDark ? .dark : .light).sheet, blur: 30, elevated: false) {
                Color.clear
            }
        )
    }
}

private struct ReplyMoreButton: View {
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 13, onTap: onTap) {
            Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: isDark ? Colors.white38 : AppGlass.of(isDark ? .dark : .light).ink2
            )
            .padding(4)
        }
    }
}

private struct ReplyComposer: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var text: String
    let isDark: Bool
    let isSending: Bool
    let onSend: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        HStack(alignment: .bottom, spacing: 0) {
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: L10n.ticketReplyHint,
                    hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: InputBorder.none
                ),
                style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? .white : AppColors.textPrimary
                ),
                textCapitalization: .sentences,
                maxLines: 4,
                minLines: 1,
                focus: $focused
            )
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isDark ? AppColors.darkBg : AppColors.grey100)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        focused
                            ? (isDark ? AppColors.primaryLight : AppColors.primary)
                            : scheme.inputBorder,
                        lineWidth: focused ? 1.5 : 1
                    )
            )
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            Spacer().frame(width: 8)
            ZStack {
                if isSending {
                    CircularProgressIndicator(color: .white, strokeWidth: 2, size: 18)
                } else {
                    Icon(Icons.send_rounded, size: 20, color: .white)
                }
            }
            .frame(width: 44, height: 44)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
            .contentShape(Circle())
            .pressable(enabled: !isSending) { onSend() }
        }
        .padding(EdgeInsets.fromLTRB(12, 8, 12, 8))
        .frame(maxWidth: .infinity)
        .background(
            GlassSurface(borderRadius: .zero, fill: AppGlass.of(colorScheme).sheet, blur: 24, elevated: false) {
                Color.clear
            }
            .ignoresSafeArea(.container, edges: .bottom)
        )
    }
}

private struct CenteredMessage: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let color: Color
    let message: String

    var body: some View {
        VStack(spacing: 0) {
            Icon(icon, size: 48, color: color)
            Spacer().frame(height: 16)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
