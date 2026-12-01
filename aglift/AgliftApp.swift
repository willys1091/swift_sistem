import SwiftUI

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        #if DEBUG
        DebugLaunch.seedSession()
        DebugLaunch.scheduleViewHooks()
        #endif
        LineBreakPatch.apply()
        AppFont.registerFonts()
        RefreshControlAppearance.hideNativeSpinner()
        ConnectivityMonitor.shared.start()
        let push = PushNotificationService.shared
        push.configure(
            onTap: { PushNotificationRouter.open($0) },
            onMessage: { PushNotificationRouter.refreshBadge() }
        )
        push.attach(api: AppDependencies.shared.api, storage: AppDependencies.shared.storage)
        LocaleViewModel.shared.addListener {
            Task { await push.registerToken() }
        }
        #if DEBUG
        DebugLaunch.attachPushDelegate()
        DebugLaunch.injectPushTap()
        #endif
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushNotificationService.shared.setApnsToken(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        debugLog("[PUSH] Gagal registrasi APNs: \(error.localizedDescription)")
    }
}

@main
struct AgliftApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .withAppEnvironment()
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .onAppear {
                    if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
                        AppOverlay.shared.attach(to: scene)
                    }
                    AppDependencies.shared.theme.applyToWindows()
                }
        }
    }
}
