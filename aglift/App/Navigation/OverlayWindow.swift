import SwiftUI
import Observation

final class OverlayWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        if hit === rootViewController?.view { return nil }
        return hit
    }
}

final class OverlayHostingController: UIHostingController<AnyView> {
    private var mainTop: UIViewController? { Presenter.topViewController() }

    override var prefersStatusBarHidden: Bool { mainTop?.prefersStatusBarHidden ?? false }
    override var preferredStatusBarStyle: UIStatusBarStyle { mainTop?.preferredStatusBarStyle ?? .default }
}

final class OverlayEntry: Identifiable {
    let id = UUID()
    let view: AnyView
    let interactive: Bool

    init(view: AnyView, interactive: Bool) {
        self.view = view
        self.interactive = interactive
    }

    func remove() {
        AppOverlay.shared.remove(self)
    }
}

@Observable
final class AppOverlay {
    static let shared = AppOverlay()

    var entries: [OverlayEntry] = []
    @ObservationIgnored private var window: OverlayWindow?

    private init() {}

    func attach(to scene: UIWindowScene) {
        guard window == nil else { return }
        let window = OverlayWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        let host = OverlayHostingController(rootView: AnyView(OverlayRootView().withAppEnvironment()))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.backgroundColor = .clear
        window.isHidden = true
        self.window = window
        AppDependencies.shared.theme.applyToWindows()
    }

    @discardableResult
    func insert<V: View>(interactive: Bool = true, @ViewBuilder _ content: () -> V) -> OverlayEntry {
        let entry = OverlayEntry(view: AnyView(content()), interactive: interactive)
        entries.append(entry)
        refreshVisibility()
        return entry
    }

    func remove(_ entry: OverlayEntry) {
        entries.removeAll { $0.id == entry.id }
        refreshVisibility()
    }

    @ObservationIgnored private var hideWork: DispatchWorkItem?

    func refreshVisibility() {
        let needed = !entries.isEmpty || !Fluttertoast.shared.active.isEmpty
        hideWork?.cancel()
        if needed {
            window?.isHidden = false
        } else {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                let stillNeeded = !self.entries.isEmpty || !Fluttertoast.shared.active.isEmpty
                if !stillNeeded { self.window?.isHidden = true }
            }
            hideWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
        }
    }
}

private struct OverlayRootView: View {
    @State private var overlay = AppOverlay.shared
    @State private var toasts = Fluttertoast.shared

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.clear.allowsHitTesting(false)
                ForEach(overlay.entries) { entry in
                    entry.view
                        .allowsHitTesting(entry.interactive)
                        .environment(\.screenPadding, proxy.safeAreaInsets)
                        .environment(\.screenSize, CGSize(width: proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing, height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom))
                }
                ToastLayer(toasts: toasts)
            }
        }
    }
}
