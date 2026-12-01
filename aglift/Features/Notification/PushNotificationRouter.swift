import SwiftUI

enum PushNotificationRouter {
    private static let screenKinds: Set<String> = ["task", "project", "ticket", "settlement"]

    static func opensDetail(_ n: NotificationModel) -> Bool {
        n.target.opensSomething
            && (screenKinds.contains(n.target.kind) || FinanceRequestKind.fromModule(n.target.kind) != nil)
    }

    private static func hasSession() -> Bool {
        let storage = AppDependencies.shared.storage
        let token = storage.getToken()
        return token != nil && !token!.isEmpty && storage.getSelectedEntity() != nil
    }

    static func open(_ data: JSON) -> Bool {
        if !hasSession() { return false }

        let owner = JsonParser.toInt(data["user_id"])
        let active = JsonParser.toInt(AppDependencies.shared.storage.getSelectedEntity()?["id"])
        if let owner, let active, owner != active {
            CustomSnackbar.show(
                message: L10n.notificationOtherWorkspace,
                type: .warning,
                duration: 4
            )
            return true
        }

        let n = NotificationModel.fromPush(data)
        Task { await open(n) }
        return true
    }

    private static func open(_ n: NotificationModel) async {
        Presenter.dismissAll()
        let notifications = AppDependencies.shared.notification
        if opensDetail(n) {
            await openNotification(n)
        } else {
            Task { await notifications.markRead(n) }
            await AppRouter.shared.pushForResult(NotificationScreen())
        }
        Task { await notifications.refreshSummary() }
    }

    static func refreshBadge() {
        if !hasSession() { return }
        Task { await AppDependencies.shared.notification.refreshSummary() }
    }
}
