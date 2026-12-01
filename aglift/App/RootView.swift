import SwiftUI

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Environment(ThemeViewModel.self) private var theme

    var body: some View {
        @Bindable var router = router
        ZStack {
            switch router.root {
            case .splash:
                SplashScreen()
                    .overlay { PageSnackBarHost() }
                    .modifier(RootSlot(generation: router.rootGeneration, transition: RootTransition.splashTransition))
            case .login:
                LoginScreen()
                    .appWallpaper()
                    .overlay { PageSnackBarHost() }
                    .modifier(RootSlot(generation: router.rootGeneration, transition: router.rootTransition.transition))
            case .entity:
                EntityScreen()
                    .appWallpaper()
                    .overlay { PageSnackBarHost() }
                    .modifier(RootSlot(generation: router.rootGeneration, transition: router.rootTransition.transition))
            case .dashboard:
                NavigationStack(path: $router.path) {
                    DashboardScreen()
                        .appWallpaper()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { route in
                            route.view
                        }
                }
                .task {
                    #if DEBUG
                    if let view = DebugLaunch.consumeRoute() {
                        AppRouter.shared.push(view)
                    }
                    #endif
                }
                .modifier(RootSlot(generation: router.rootGeneration, transition: router.rootTransition.transition))
            case .updateRequired(let payload, let currentVersion):
                UpdateRequiredScreen(payload: payload, currentVersion: currentVersion)
                    .overlay { PageSnackBarHost() }
                    .modifier(RootSlot(generation: router.rootGeneration, transition: router.rootTransition.transition))
            }
        }
        .readSafeArea()
        .preferredColorScheme(theme.colorScheme)
    }
}

private struct RootSlot: ViewModifier {
    let generation: Int
    let transition: AnyTransition

    func body(content: Content) -> some View {
        content
            .id(generation)
            .zIndex(Double(generation))
            .transition(transition)
    }
}
