import SwiftUI

final class SessionManager {
    static let shared = SessionManager()

    private var isLoggingOut = false

    private init() {}

    func handleUnauthorized() {
        if isLoggingOut { return }
        isLoggingOut = true

        PushNotificationService.shared.forgetSession()
        AppDependencies.shared.storage.clearAll()
        AppDependencies.shared.permission.clearPermissions()

        ScaffoldMessenger.shared.clearSnackBars()
        ScaffoldMessenger.shared.showSnackBar(SnackBar(backgroundColor: AppColors.errorStrong, duration: 3) {
            HStack(spacing: 12) {
                Icon(Icons.logout_rounded, size: 20, color: .white)
                Text(L10n.sessionExpired).style(nil).frame(maxWidth: .infinity, alignment: .leading)
            }
        })

        Task {
            let d = await AppDependencies.shared.appVersion.pending?.value ?? UpdateDecision.none
            if d.forceUpdate, let p = d.payload {
                AppRouter.shared.setRoot(.updateRequired(payload: p, currentVersion: d.currentVersion))
            } else {
                AppRouter.shared.setRoot(.login)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.isLoggingOut = false
        }
    }
}
