import SwiftUI
import UserNotifications

func debugEnvFlag(_ key: String) -> Bool {
    #if DEBUG
    return ProcessInfo.processInfo.environment[key] == "1"
    #else
    return false
    #endif
}

#if DEBUG
enum DebugLaunch {
    private static var env: [String: String] { ProcessInfo.processInfo.environment }
    private static var consumed = false

    static func seedSession() {
        let defaults = PrefixedDefaults(prefix: StorageService.keyPrefix)
        if env["AGLIFT_CLEAR"] == "1" {
            defaults.removeAll()
        }
        if let token = env["AGLIFT_TOKEN"], !token.isEmpty {
            defaults.set(token, forKey: "auth_token")
            let user: [String: Any?] = ["id": 1, "name": env["AGLIFT_USER_NAME"] ?? "Demo", "email": env["AGLIFT_USER_EMAIL"] ?? "demo@aglift.app", "token": token, "role": nil]
            defaults.set(jsonEncode(user), forKey: "user_data")
        }
        if let entity = env["AGLIFT_ENTITY"], !entity.isEmpty {
            defaults.set(entity, forKey: "selected_entity")
        }
        if let locale = env["AGLIFT_LOCALE"], !locale.isEmpty {
            defaults.set(locale, forKey: "app_locale")
        }
        if let theme = env["AGLIFT_THEME"], !theme.isEmpty {
            defaults.set(theme, forKey: "theme_override")
        }
    }

    static var fanFreeze: Double? {
        env["AGLIFT_FAN_T"].flatMap(Double.init)
    }

    static var initialTab: NavItem {
        switch env["AGLIFT_TAB"] {
        case "approval": return .approval
        case "mytask": return .myTask
        case "account": return .account
        default: return .home
        }
    }

    private static var consumedKeys: Set<String> = []

    static func consume(_ key: String) -> String? {
        guard !consumedKeys.contains(key), let value = env[key], !value.isEmpty else { return nil }
        consumedKeys.insert(key)
        return value
    }

    static func consumeInt(_ key: String) -> Int? {
        consume(key).flatMap { Int($0) }
    }

    static func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { action() }
    }

    static func scheduleViewHooks() {
        if let delay = env["AGLIFT_SCROLL_END"].flatMap(Double.init) {
            for extra in [0, 0.5, 1.0, 1.5, 2.5, 3.5] {
                after(delay + extra) { scrollAllToEnd() }
            }
        }
        if let delay = env["AGLIFT_FOCUS_LAST"].flatMap(Double.init) {
            after(delay) { focusLastInput() }
        }
        let scrollTo = (env["AGLIFT_SCROLL_TO"] ?? "").split(separator: ":").compactMap { Double($0) }
        if scrollTo.count == 2 {
            for extra in [0, 0.5, 1.0, 1.5, 2.5] {
                after(scrollTo[0] + extra) { scrollAll(to: scrollTo[1]) }
            }
        }
    }

    private static var visibleWindows: [UIWindow] {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .filter { !$0.isHidden }
            .enumerated()
            .sorted { ($0.element.windowLevel.rawValue, $0.offset) < ($1.element.windowLevel.rawValue, $1.offset) }
            .map(\.element)
    }

    private static func visit(_ view: UIView, _ action: (UIView) -> Void) {
        guard !view.isHidden, view.alpha > 0.01 else { return }
        action(view)
        for sub in view.subviews { visit(sub, action) }
    }

    private static func scrollAllToEnd() {
        for window in visibleWindows {
            visit(window) { view in
                guard let scroll = view as? UIScrollView else { return }
                let inset = scroll.adjustedContentInset
                let maxY = scroll.contentSize.height + inset.bottom - scroll.bounds.height
                guard maxY > -inset.top + 0.5 else { return }
                scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: maxY), animated: false)
            }
        }
    }

    private static func scrollAll(to y: Double) {
        for window in visibleWindows {
            visit(window) { view in
                guard let scroll = view as? UIScrollView else { return }
                let inset = scroll.adjustedContentInset
                let maxY = scroll.contentSize.height + inset.bottom - scroll.bounds.height
                guard maxY > -inset.top + 0.5 else { return }
                scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: min(maxY, -inset.top + y)), animated: false)
            }
        }
    }

    private static func focusLastInput() {
        var last: UIView?
        for window in visibleWindows {
            visit(window) { view in
                let editable = (view as? UITextField)?.isEnabled == true || (view as? UITextView)?.isEditable == true
                guard editable, view.canBecomeFirstResponder else { return }
                guard view.convert(view.bounds, to: nil).intersects(window.bounds) else { return }
                last = view
            }
        }
        last?.becomeFirstResponder()
    }

    static func injectPushTap() {
        guard let raw = consume("AGLIFT_PUSH_TAP"), let data = jsonDecode(raw) as? JSON else { return }
        if let delay = env["AGLIFT_PUSH_TAP_DELAY"].flatMap(Double.init) {
            after(delay) { PushNotificationService.shared.handleTap(data) }
        } else {
            PushNotificationService.shared.handleTap(data)
        }
    }

    static func attachPushDelegate() {
        guard !PushNotificationService.shared.isAvailable, debugEnvFlag("AGLIFT_PUSH_DELEGATE") else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = PushNotificationService.shared
        Task { _ = try? await center.requestAuthorization(options: [.alert, .badge, .sound]) }
    }

    static func runAction(quickAdd: @escaping () -> Void, openMyTask: @escaping (String) -> Void = { _ in }) {
        guard let raw = consume("AGLIFT_ACTION") else { return }
        let parts = raw.split(separator: ":", maxSplits: 1).map(String.init)
        let name = parts[0]
        let arg = parts.count > 1 ? parts[1] : ""
        after(2.0) {
            Task { @MainActor in
                switch name {
                case "notifUnread": AppDependencies.shared.notification.setUnreadOnly(true)
                case "notifOpen":
                    let provider = AppDependencies.shared.notification
                    for _ in 0..<40 where provider.items.isEmpty {
                        try? await Task.sleep(for: .milliseconds(250))
                    }
                    if let index = Int(arg), provider.items.indices.contains(index) {
                        await openNotification(provider.items[index])
                    }
                case "pushTap":
                    if let data = jsonDecode(arg) as? JSON {
                        PushNotificationService.shared.handleTap(data)
                    }
                case "pushMessage": PushNotificationRouter.refreshBadge()
                case "taskFilter": await showTaskFilterSheet()
                case "projectFilter": await showProjectFilterSheet()
                case "ticketFilter": await showTicketFilterSheet()
                case "settlementCreate": _ = await showSettlementAdvancePicker()
                case "settlementDetailForm": await showSettlementDetailForm(settlementId: Int(arg) ?? 0)
                case "financeRequestDetailForm":
                    let financeArgs = arg.split(separator: ":").map(String.init)
                    if let kind = financeKind(financeArgs.first ?? "") {
                        await showFinanceRequestDetailForm(AppDependencies.shared.financeRequest.of(kind), headerId: financeArgs.count > 1 ? Int(financeArgs[1]) ?? 0 : 0)
                    }
                case "projectDuplicate":
                    if let p = AppDependencies.shared.project.projects.first(where: { $0.id == Int(arg) }) {
                        showProjectDuplicateSheet(p)
                    }
                case "taskEdit":
                    if let t = AppDependencies.shared.myTask.currentTask {
                        _ = await showEditTaskSheet(t)
                    }
                case "logoutDialog":
                    _ = await Presenter.showDialog {
                        CustomAlertDialog(title: L10n.logout, message: L10n.profileLogoutNote, onConfirm: {})
                    }
                case "confirmDialog":
                    _ = await CustomAlertDialog.show(
                        title: L10n.delete,
                        message: L10n.taskCommentDeleteConfirm,
                        confirmLabel: L10n.delete,
                        cancelLabel: L10n.cancel,
                        confirmColor: AppColors.error
                    )
                case "snackbar":
                    CustomSnackbar.show(message: L10n.approvalApproved, type: .success)
                case "snackQuick":
                    CustomSnackbar.show(message: L10n.approvalApproved, type: .success)
                    quickAdd()
                case "toast":
                    Fluttertoast.showToast(msg: L10n.ticketReplyEmptyValidation, backgroundColor: AppColors.errorStrong, textColor: .white)
                case "goLogin":
                    AppRouter.shared.setRoot(.login)
                case "taskDeleteDialog":
                    _ = await Presenter.showDialog { TaskDeleteDialog() }
                case "myTaskDue": openMyTask(arg)
                case "quickAdd": quickAdd()
                default: break
                }
            }
        }
    }

    static func consumeRoute() -> AnyView? {
        guard !consumed, let route = env["AGLIFT_ROUTE"], !route.isEmpty else { return nil }
        consumed = true
        let parts = route.split(separator: ":").map(String.init)
        let id = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        switch parts[0] {
        case "taskDetail": return AnyView(TaskDetailScreen(taskId: id, initialTab: parts.count > 2 ? Int(parts[2]) ?? 0 : 0))
        case "taskForm": return AnyView(TaskFormScreen())
        case "projects": return AnyView(ProjectScreen())
        case "projectDetail": return AnyView(ProjectDetailScreen(projectId: id, initialTab: parts.count > 2 ? Int(parts[2]) ?? 0 : 0))
        case "projectForm": return AnyView(ProjectFormScreen())
        case "projectEdit": return AnyView(DebugProjectEdit(projectId: id))
        case "tickets": return AnyView(TicketScreen())
        case "ticketDetail": return AnyView(TicketDetailScreen(ticketId: id))
        case "ticketForm": return AnyView(TicketFormScreen())
        case "changePassword": return AnyView(ChangePasswordScreen())
        case "more": return AnyView(MoreScreen())
        case "finance": return AnyView(FinanceScreen())
        case "settlements": return AnyView(SettlementScreen())
        case "settlementDetail": return AnyView(SettlementDetailScreen(settlementId: id))
        case "financeRequests":
            guard let kind = financeKind(parts.count > 1 ? parts[1] : "") else { return nil }
            return AnyView(FinanceRequestScreen().environment(AppDependencies.shared.financeRequest.of(kind)))
        case "financeRequestDetail":
            guard let kind = financeKind(parts.count > 1 ? parts[1] : "") else { return nil }
            let requestId = parts.count > 2 ? Int(parts[2]) ?? 0 : 0
            return AnyView(FinanceRequestDetailScreen(requestId: requestId).environment(AppDependencies.shared.financeRequest.of(kind)))
        case "financeRequestForm":
            guard let kind = financeKind(parts.count > 1 ? parts[1] : "") else { return nil }
            return AnyView(FinanceRequestFormScreen().environment(AppDependencies.shared.financeRequest.of(kind)))
        case "financeRequestEdit":
            guard let kind = financeKind(parts.count > 1 ? parts[1] : "") else { return nil }
            let requestId = parts.count > 2 ? Int(parts[2]) ?? 0 : 0
            return AnyView(DebugFinanceEdit(requestId: requestId).environment(AppDependencies.shared.financeRequest.of(kind)))
        case "inbox": return AnyView(InboxScreen())
        case "notifications": return AnyView(NotificationScreen())
        case "faq": return AnyView(FaqScreen())
        case "privacyPolicy": return AnyView(LegalScreen(document: .privacyPolicy))
        case "termsConditions": return AnyView(LegalScreen(document: .termsConditions))
        case "updateRequired":
            return AnyView(UpdateRequiredScreen(
                payload: AppVersionPayload(
                    latestVersion: "9.9.9",
                    androidUrl: "https://play.google.com/store/apps/details?id=com.aglift.sistem_aglift",
                    iosUrl: "https://apps.apple.com/app/id0000000000",
                    notes: route.firstIndex(of: ":").map { String(route[route.index(after: $0)...]) } ?? ""
                ),
                currentVersion: "1.0.0"
            ))
        default: return nil
        }
    }

    private static func financeKind(_ raw: String) -> FinanceRequestKind? {
        switch raw {
        case "advance": return .advance
        case "reimbursement": return .reimbursement
        case "pettyCash": return .pettyCash
        default: return nil
        }
    }
}

private struct DebugFinanceEdit: View {
    @Environment(FinanceRequestViewModel.self) private var provider
    let requestId: Int
    @State private var model: FinanceRequestModel?

    var body: some View {
        Group {
            if let model {
                FinanceRequestFormScreen(existing: model)
            } else {
                Color.clear
            }
        }
        .task {
            await provider.fetchDetail(requestId)
            model = provider.current
        }
    }
}

private struct DebugProjectEdit: View {
    @Environment(ProjectViewModel.self) private var provider
    let projectId: Int
    @State private var model: ProjectModel?

    var body: some View {
        Group {
            if let model {
                ProjectFormScreen(existing: model)
            } else {
                Color.clear
            }
        }
        .task {
            await provider.fetchProjectDetail(projectId)
            model = provider.currentProject
        }
    }
}
#endif
