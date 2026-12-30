import SwiftUI

private let notificationProjectColor = Color(hex: 0xFF5C6BC0)
private let notificationTicketColor = Color(hex: 0xFFFF7043)
private let notificationOrangeColor = Color(hex: 0xFFF57C00)
private let notificationBirthdayColor = Color(hex: 0xFFEC407A)

func notificationTitle(_ n: NotificationModel) -> String {
    let id = n.target.id.map { String($0) } ?? ""
    let number = JsonParser.toStr(n.extra["ticket_number"]) ?? ""
    let subject = n.subject ?? ""

    switch n.type {
    case "task_completed":
        return L10n.notifTypeTaskCompleted
    case "new_task":
        return L10n.notifTypeNewTask
    case "sub_task_created":
        return id.isEmpty ? n.text : L10n.notifTypeSubTaskCreated(id)
    case "task_updated":
        return L10n.notifTypeTaskUpdated
    case "sub_task_assignee_added":
        return id.isEmpty ? n.text : L10n.notifTypeSubTaskAssigneeAdded(id)
    case "sub_task_completed":
        return L10n.notifTypeSubTaskCompleted
    case "task_note":
        return L10n.notifTypeTaskNote
    case "new_project_note":
        return L10n.notifTypeNewProjectNote
    case "birthday_reminder":
        let date = notificationBirthdayLabel(JsonParser.toStr(n.extra["birthday"]))
        let others = JsonParser.toInt(n.extra["others_count"]) ?? 0
        guard !subject.isEmpty, let date else { return n.text }
        return others > 0
            ? L10n.notifTypeBirthdayOthers(subject, others, date)
            : L10n.notifTypeBirthday(subject, date)
    case "new_project_member":
        return L10n.notifTypeNewProjectMember
    case "lead_agent_assigned":
        return L10n.notifTypeLeadAgentAssigned
    case "task_comment":
        return id.isEmpty ? n.text : L10n.notifTypeTaskComment(id)
    case "new_lead_created":
        return L10n.notifTypeNewLeadCreated
    case "new_expense_admin":
        return L10n.notifTypeNewExpenseAdmin
    case "new_ticket":
        return number.isEmpty ? n.text : L10n.notifTypeNewTicket(number)
    case "new_user":
        return subject.isEmpty ? n.text : L10n.notifTypeNewUser(subject)
    case "new_ticket_requester":
        return number.isEmpty ? n.text : L10n.notifTypeNewTicketRequester(number)
    case "new_expense_status":
        return L10n.notifTypeNewExpenseStatus
    case "new_project":
        return L10n.notifTypeNewProject
    case "new_ticket_reply":
        return number.isEmpty ? n.text : L10n.notifTypeNewTicketReply(number)
    case "new_discussion":
        return L10n.notifTypeNewDiscussion
    case "task_comment_mention":
        return id.isEmpty ? n.text : L10n.notifTypeTaskCommentMention(id)
    case "ticket_agent":
        return number.isEmpty ? n.text : L10n.notifTypeTicketAgent(number)
    case "new_chat":
        return L10n.notifTypeNewChat
    case "new_notice":
        return L10n.notifTypeNewNotice
    case "task_note_mention":
        return id.isEmpty ? n.text : L10n.notifTypeTaskNoteMention(id)
    case "project_note_mention":
        return id.isEmpty ? n.text : L10n.notifTypeProjectNoteMention(id)
    case "new_company_register":
        return L10n.notifTypeNewCompanyRegister
    case "zoom_invite_host":
        return L10n.notifTypeZoomInviteHost
    case "zoom_invite":
        return L10n.notifTypeZoomInvite
    case "new_user_via_link":
        return L10n.notifTypeNewUserViaLink
    default:
        return !n.text.isEmpty ? n.text : subject
    }
}

func notificationSubtitle(_ n: NotificationModel) -> String? {
    if n.type == "birthday_reminder" || n.type == "new_user" { return nil }
    return n.subject
}

private func notificationBirthdayLabel(_ raw: String?) -> String? {
    guard let raw else { return nil }
    let parts = raw.components(separatedBy: "-")
    guard parts.count == 2,
          let month = Int(parts[0].trimmingCharacters(in: .whitespacesAndNewlines)),
          let day = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
    if month < 1 || month > 12 || day < 1 || day > 31 { return nil }
    return DateFormat("d MMM", AppDateFormatter.localeTag).format(DateTime(2000, month, day))
}

func notificationVisual(_ n: NotificationModel) -> (icon: IconData, color: Color) {
    switch n.type {
    case "task_completed", "sub_task_completed":
        return (Icons.task_alt_rounded, AppColors.success)
    case "new_task", "sub_task_assignee_added":
        return (Icons.assignment_ind_rounded, AppColors.primary)
    case "sub_task_created":
        return (Icons.checklist_rounded, AppColors.primary)
    case "task_updated":
        return (Icons.edit_note_rounded, AppColors.info)
    case "task_comment":
        return (Icons.chat_bubble_rounded, AppColors.primary)
    case "task_comment_mention", "task_note_mention", "project_note_mention":
        return (Icons.alternate_email_rounded, AppColors.primary)
    case "task_note", "new_project_note":
        return (Icons.sticky_note_2_rounded, notificationOrangeColor)
    case "new_discussion":
        return (Icons.forum_rounded, notificationProjectColor)
    case "birthday_reminder":
        return (Icons.cake_rounded, notificationBirthdayColor)
    case "new_chat":
        return (Icons.chat_rounded, AppColors.info)
    case "new_notice":
        return (Icons.campaign_rounded, AppColors.error)
    case "zoom_invite", "zoom_invite_host":
        return (Icons.videocam_rounded, AppColors.info)
    case "new_user", "new_user_via_link":
        return (Icons.waving_hand_rounded, notificationOrangeColor)
    case "lead_agent_assigned", "new_lead_created":
        return (Icons.trending_up_rounded, AppColors.success)
    case "new_company_register":
        return (Icons.business_rounded, AppColors.primary)
    default:
        break
    }
    switch n.target.kind {
    case "task":
        return (Icons.task_alt_rounded, AppColors.primary)
    case "project":
        return (Icons.folder_special_rounded, notificationProjectColor)
    case "ticket":
        return (Icons.confirmation_number_rounded, notificationTicketColor)
    case "expense":
        return (Icons.payments_rounded, notificationOrangeColor)
    case "reimbursement":
        return (Icons.receipt_long_rounded, Color(hex: 0xFFC2185B))
    case "pettycash":
        return (Icons.savings_rounded, Color(hex: 0xFF2E7D32))
    case "settlement":
        return (Icons.fact_check_rounded, Color(hex: 0xFF0288D1))
    default:
        return (Icons.notifications_rounded, AppColors.primary)
    }
}

@MainActor
func openNotification(_ n: NotificationModel) async {
    let provider = AppDependencies.shared.notification
    Task { await provider.markRead(n) }
    guard let id = n.target.id else { return }
    let view = n.target.view
    switch n.target.kind {
    case "task":
        let tab = view == "sub_tasks"
            ? TaskDetailScreen.tabSubTasks
            : view == "comments" || view == "notes"
                ? TaskDetailScreen.tabActivity
                : 0
        await AppRouter.shared.pushForResult(TaskDetailScreen(taskId: id, initialTab: tab))
        return
    case "project":
        await AppRouter.shared.pushForResult(ProjectDetailScreen(
            projectId: id,
            initialTab: view == "discussion" ? ProjectDetailScreen.tabDiscussion : 0
        ))
        return
    case "ticket":
        await AppRouter.shared.pushForResult(TicketDetailScreen(ticketId: id))
        return
    case "settlement":
        await AppRouter.shared.pushForResult(SettlementDetailScreen(settlementId: id))
        return
    default:
        break
    }
    if let kind = FinanceRequestKind.fromModule(n.target.kind) {
        await openFinanceRequestDetail(kind, id: id)
    }
}

struct NotificationActorAvatar: View {
    @Environment(\.colorScheme) private var colorScheme
    let actor: NotificationActor
    var radius: CGFloat = 8

    var body: some View {
        ZStack {
            Circle().fill(AppColors.primary.withValues(alpha: 0.15))
            if let avatar = actor.avatar {
                CachedNetworkImage(
                    imageUrl: avatar,
                    placeholder: { initialView },
                    errorWidget: { initialView }
                )
                .frame(width: radius * 2, height: radius * 2)
                .clipShape(Circle())
            } else {
                initialView
            }
        }
        .frame(width: radius * 2, height: radius * 2)
    }

    private var initialView: some View {
        Text(String(actor.name.first!).uppercased())
            .style(TextStyle.titleMedium.copyWith(fontSize: radius * 0.9, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(AppColors.primary)))
    }
}

struct NotificationTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let notification: NotificationModel
    let onTap: () -> Void
    var dense = false

    var body: some View {
        let isDark = colorScheme == .dark
        let n = notification
        let unread = !n.isRead
        let visual = notificationVisual(n)
        let title = notificationTitle(n)
        let subtitle = notificationSubtitle(n)
        let time = AppDateFormatter.relativeFromDateTime(n.createdAt)
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = AppGlass.of(colorScheme).ink2
        let chip: CGFloat = dense ? 30 : 40

        let content = HStack(alignment: .top, spacing: 0) {
            Icon(visual.icon, size: dense ? 16 : 20, color: AppGlass.of(colorScheme).accentInk(visual.color))
                .frame(width: chip, height: chip)
                .background(RoundedRectangle(cornerRadius: dense ? 8 : 12).fill(visual.color.withValues(alpha: isDark ? 0.2 : 0.1)))
            Spacer().frame(width: dense ? 10 : 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: unread ? .w700 : .w500, color: fg, height: 1.3))
                    .lineLimit(2)
                if let subtitle {
                    Spacer().frame(height: 2)
                    Text(subtitle)
                        .style(TextStyle(fontSize: dense ? AppFontSize.caption : AppFontSize.small, color: muted))
                        .lineLimit(1)
                }
                Spacer().frame(height: dense ? 4 : 6)
                HStack(spacing: 0) {
                    if let actor = n.actor {
                        NotificationActorAvatar(actor: actor)
                        Spacer().frame(width: 4)
                        Text(actor.name)
                            .style(TextStyle(fontSize: AppFontSize.caption, color: muted))
                            .lineLimit(1)
                        Text(" · ")
                            .style(TextStyle(fontSize: AppFontSize.caption, color: muted))
                            .fixedSize()
                    }
                    Text(time)
                        .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: unread ? .w600 : .w400, color: unread ? AppGlass.of(colorScheme).accentInk(AppColors.primary) : muted))
                        .fixedSize()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if unread {
                Spacer().frame(width: 8)
                Circle()
                    .fill(AppGlass.of(colorScheme).accentInk(AppColors.primary))
                    .frame(width: 8, height: 8)
                    .padding(.top, 4)
            }
        }

        Group {
            if dense {
                InkWell(onTap: onTap) {
                    content
                        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(unread ? AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.04) : Color.clear)
            } else {
                GlassSurface(
                    padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
                    width: .infinity,
                    borderRadius: .circular(14),
                    tint: unread ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.05) : nil,
                    outline: unread ? AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.18) : nil,
                    onTap: onTap
                ) {
                    content
                }
            }
        }
        .accessibilityValue(unread ? L10n.notificationsFilterUnread : "")
        .accessibilityAddTraits(.isButton)
    }
}
