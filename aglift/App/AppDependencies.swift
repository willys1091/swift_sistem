import SwiftUI
import Observation

@Observable
final class AppDependencies {
    static let shared = AppDependencies()

    let storage: StorageService
    let api: ApiService

    let locale: LocaleViewModel
    let theme: ThemeViewModel
    let appVersion: AppVersionViewModel
    let auth: AuthViewModel
    let entity: EntityViewModel
    let permission: PermissionViewModel
    let dashboard: DashboardViewModel
    let myTask: MyTaskViewModel
    let project: ProjectViewModel
    let projectDiscussion: ProjectDiscussionViewModel
    let ticket: TicketViewModel
    let approval: ApprovalViewModel
    let settlement: SettlementViewModel
    let financeRequest: FinanceRequestRegistry
    let inbox: InboxViewModel
    let notification: NotificationViewModel
    let router: AppRouter

    private init() {
        let storage = StorageService()
        let api = ApiService(storage: storage)
        self.storage = storage
        self.api = api
        locale = LocaleViewModel.shared
        theme = ThemeViewModel(storage: storage)
        appVersion = AppVersionViewModel(api: api, storage: storage)
        auth = AuthViewModel(api: api, storage: storage)
        entity = EntityViewModel(api: api, storage: storage)
        permission = PermissionViewModel(api: api, storage: storage)
        dashboard = DashboardViewModel(api: api, storage: storage)
        myTask = MyTaskViewModel(api: api, storage: storage)
        project = ProjectViewModel(api: api, storage: storage)
        projectDiscussion = ProjectDiscussionViewModel(api: api, storage: storage)
        ticket = TicketViewModel(api: api, storage: storage)
        approval = ApprovalViewModel(api: api, storage: storage)
        settlement = SettlementViewModel(api: api, storage: storage)
        financeRequest = FinanceRequestRegistry(api: api, storage: storage)
        inbox = InboxViewModel(api: api, storage: storage)
        notification = NotificationViewModel(api: api, storage: storage)
        router = AppRouter.shared
    }
}

private struct AppEnvironmentModifier: ViewModifier {
    func body(content: Content) -> some View {
        let deps = AppDependencies.shared
        content
            .environment(deps.locale)
            .environment(deps.theme)
            .environment(deps.appVersion)
            .environment(deps.auth)
            .environment(deps.entity)
            .environment(deps.permission)
            .environment(deps.dashboard)
            .environment(deps.myTask)
            .environment(deps.project)
            .environment(deps.projectDiscussion)
            .environment(deps.ticket)
            .environment(deps.approval)
            .environment(deps.settlement)
            .environment(deps.financeRequest)
            .environment(deps.inbox)
            .environment(deps.notification)
            .environment(deps.router)
            .environment(\.locale, Locale(identifier: deps.locale.languageCode == "en" ? "en_US" : "id_ID"))
            .font(AppFont.inter(AppFontSize.body))
    }
}

extension View {
    func withAppEnvironment() -> some View {
        modifier(AppEnvironmentModifier())
    }
}
