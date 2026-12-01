import SwiftUI
import Observation

struct Route: Hashable, Identifiable {
    let id = UUID()
    let view: AnyView

    static func == (lhs: Route, rhs: Route) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum AppRoot: Equatable {
    case splash
    case login
    case entity
    case dashboard
    case updateRequired(payload: AppVersionPayload, currentVersion: String)

    var isUpdateRequired: Bool {
        if case .updateRequired = self { return true }
        return false
    }
}

@Observable
final class AppRouter {
    static let shared = AppRouter()

    var root: AppRoot = .splash
    var rootGeneration = 0
    var rootTransition: RootTransition = .cupertino
    var path: [Route] = [] {
        didSet { resumeRemoved(old: oldValue) }
    }
    var popGestureBlockers = 0

    @ObservationIgnored private var continuations: [UUID: CheckedContinuation<Any?, Never>] = [:]
    @ObservationIgnored private var pendingResults: [UUID: Any] = [:]

    private init() {}

    func push<V: View>(_ view: V) {
        path.append(Route(view: AnyView(RouteScreen { view })))
    }

    @discardableResult
    func pushForResult<V: View>(_ view: V) async -> Any? {
        let route = Route(view: AnyView(RouteScreen { view }))
        return await withCheckedContinuation { continuation in
            continuations[route.id] = continuation
            path.append(route)
        }
    }

    func pushForResult<V: View, T>(_ view: V, as type: T.Type) async -> T? {
        await pushForResult(view) as? T
    }

    func pop(_ result: Any? = nil) {
        guard let last = path.last else { return }
        if let result { pendingResults[last.id] = result }
        path.removeLast()
    }

    func mountedCheck() -> () -> Bool {
        let routeId = path.last?.id
        return { [weak self] in
            guard let routeId, let self else { return true }
            return self.path.contains { $0.id == routeId }
        }
    }

    func popToRoot() {
        path.removeAll()
    }

    func replaceTop<V: View>(_ view: V) {
        var newPath = path
        if !newPath.isEmpty { newPath.removeLast() }
        newPath.append(Route(view: AnyView(RouteScreen { view })))
        path = newPath
    }

    func setRoot(_ newRoot: AppRoot, animated: Bool = true, transition: RootTransition = .cupertino) {
        Presenter.dismissAll()
        let deferPathReset = animated && newRoot != .dashboard && !path.isEmpty
        if !deferPathReset { path.removeAll() }
        rootTransition = transition
        if animated {
            withAnimation(.linear(duration: transition.duration)) {
                root = newRoot
                rootGeneration += 1
            }
        } else {
            root = newRoot
            rootGeneration += 1
        }
        if deferPathReset {
            let generation = rootGeneration
            DispatchQueue.main.asyncAfter(deadline: .now() + transition.duration) { [weak self] in
                guard let self, self.rootGeneration == generation, self.root != .dashboard else { return }
                self.path.removeAll()
            }
        }
    }

    private func resumeRemoved(old: [Route]) {
        let currentIds = Set(path.map(\.id))
        for route in old where !currentIds.contains(route.id) {
            let result = pendingResults.removeValue(forKey: route.id)
            if let continuation = continuations.removeValue(forKey: route.id) {
                continuation.resume(returning: result)
            }
        }
    }
}

private struct RouteScreen<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .overlay { PageSnackBarHost() }
            .appWallpaper()
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
    }
}

private struct PopGestureDisabledModifier: ViewModifier {
    let disabled: Bool

    func body(content: Content) -> some View {
        content
            .onAppear { if disabled { AppRouter.shared.popGestureBlockers += 1 } }
            .onDisappear { if disabled { AppRouter.shared.popGestureBlockers = max(0, AppRouter.shared.popGestureBlockers - 1) } }
    }
}

extension View {
    func popGestureDisabled(_ disabled: Bool = true) -> some View {
        modifier(PopGestureDisabledModifier(disabled: disabled))
    }
}

extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1 && AppRouter.shared.popGestureBlockers == 0
    }

    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }
}
