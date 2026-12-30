import SwiftUI
import Observation

@Observable
final class ModalController {
    var isShown = false
    @ObservationIgnored weak var host: UIViewController?
    @ObservationIgnored var continuation: CheckedContinuation<Any?, Never>?
    @ObservationIgnored var exitDuration: Double = 0.2
    @ObservationIgnored private var isClosing = false
    @ObservationIgnored var onClosed: (() -> Void)?
    @ObservationIgnored weak var savedResponder: UIResponder?

    fileprivate func restoreFocus() {
        if let view = savedResponder as? UIView, view.window != nil {
            view.becomeFirstResponder()
        }
        savedResponder = nil
    }

    func pop(_ result: Any? = nil) {
        guard !isClosing else { return }
        isClosing = true
        restoreFocus()
        withAnimation(.easeIn(duration: exitDuration)) {
            isShown = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + exitDuration) { [weak self] in
            guard let self else { return }
            let finish = {
                self.continuation?.resume(returning: result)
                self.continuation = nil
                self.onClosed?()
            }
            if let host = self.host, host.presentingViewController != nil {
                host.dismiss(animated: false, completion: finish)
            } else {
                finish()
            }
        }
    }

    func forceClose() {
        guard !isClosing else { return }
        isClosing = true
        continuation?.resume(returning: nil)
        continuation = nil
        host?.dismiss(animated: false)
        savedResponder = nil
    }
}

private struct ModalControllerKey: EnvironmentKey {
    static let defaultValue: ModalController? = nil
}

extension EnvironmentValues {
    var modal: ModalController? {
        get { self[ModalControllerKey.self] }
        set { self[ModalControllerKey.self] = newValue }
    }

    var viewInsetsBottom: CGFloat {
        get { self[ViewInsetsBottomKey.self] }
        set { self[ViewInsetsBottomKey.self] = newValue }
    }
}

private struct ViewInsetsBottomKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

struct BottomSheetConfig {
    var isScrollControlled = false
    var backgroundColor: Color? = nil
    var barrierColor: Color = Colors.black54
    var isDismissible = true
    var enableDrag = true
    var useSafeArea = false
    var topRadius: CGFloat = 28
    var showDragHandle = false
    var maxWidth: CGFloat = 640
}

struct DialogConfig {
    var barrierDismissible = true
    var barrierColor: Color = Colors.black54
}

final class ModalHostingController: UIHostingController<AnyView> {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }
}

enum Presenter {
    private static var active: [ModalController] = []

    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow && !($0 is OverlayWindow) }
            ?? scenes.flatMap(\.windows).first { !($0 is OverlayWindow) }
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }

    @discardableResult
    static func showModalBottomSheet<Content: View>(
        isScrollControlled: Bool = false,
        backgroundColor: Color? = nil,
        barrierColor: Color = Colors.black54,
        isDismissible: Bool = true,
        enableDrag: Bool = true,
        useSafeArea: Bool = false,
        topRadius: CGFloat = 28,
        showDragHandle: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) async -> Any? {
        let config = BottomSheetConfig(
            isScrollControlled: isScrollControlled,
            backgroundColor: backgroundColor,
            barrierColor: barrierColor,
            isDismissible: isDismissible,
            enableDrag: enableDrag,
            useSafeArea: useSafeArea,
            topRadius: topRadius,
            showDragHandle: showDragHandle
        )
        return await present(exitDuration: 0.2) { controller in
            AnyView(BottomSheetContainer(config: config, controller: controller, content: content))
        }
    }

    @discardableResult
    static func showDialog<Content: View>(
        barrierDismissible: Bool = true,
        barrierColor: Color = Colors.black54,
        @ViewBuilder content: @escaping () -> Content
    ) async -> Any? {
        let config = DialogConfig(barrierDismissible: barrierDismissible, barrierColor: barrierColor)
        return await present(exitDuration: 0.15) { controller in
            AnyView(DialogContainer(config: config, controller: controller, content: content))
        }
    }

    @discardableResult
    static func showFullScreen<Content: View>(
        transition: AnyTransition = .opacity,
        duration: Double = 0.25,
        @ViewBuilder content: @escaping () -> Content
    ) async -> Any? {
        await present(exitDuration: duration) { controller in
            AnyView(FullScreenContainer(controller: controller, transition: transition, duration: duration, content: content))
        }
    }

    private static func present(exitDuration: Double, build: (ModalController) -> AnyView) async -> Any? {
        guard let top = topViewController() else { return nil }
        let controller = ModalController()
        controller.exitDuration = exitDuration
        let root = build(controller)
            .environment(\.modal, controller)
            .withAppEnvironment()
        let host = ModalHostingController(rootView: AnyView(root))
        host.modalPresentationStyle = .overFullScreen
        host.view.backgroundColor = .clear
        controller.host = host
        active.append(controller)
        controller.onClosed = { [weak controller] in
            active.removeAll { $0 === controller }
        }
        controller.savedResponder = UIResponder.currentFirstResponder()
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        return await withCheckedContinuation { continuation in
            controller.continuation = continuation
            top.present(host, animated: false)
        }
    }

    static func windowSafeAreaInsets() -> EdgeInsets {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow && !($0 is OverlayWindow) }
            ?? scenes.flatMap(\.windows).first { !($0 is OverlayWindow) }
        let i = window?.safeAreaInsets ?? .zero
        return EdgeInsets(top: i.top, leading: i.left, bottom: i.bottom, trailing: i.right)
    }

    static var topModal: ModalController? { active.last }

    #if DEBUG
    static func debugPopTop() {
        active.last?.pop()
    }
    #endif

    static func dismissAll() {
        let all = active
        active.removeAll()
        for controller in all.reversed() {
            controller.forceClose()
        }
    }
}

private struct BottomSheetContainer<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let config: BottomSheetConfig
    let controller: ModalController
    @ViewBuilder let content: () -> Content

    @State private var dragOffset: CGFloat = 0
    @State private var sheetHeight: CGFloat = 0
    @State private var keyboardHeight: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let window = Presenter.windowSafeAreaInsets()
            let fullHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            ZStack(alignment: .bottom) {
                config.barrierColor
                    .opacity(controller.isShown ? 1 : 0)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if config.isDismissible { controller.pop() }
                    }

                if controller.isShown {
                    sheet(maxHeight: config.isScrollControlled ? fullHeight - (config.useSafeArea ? window.top : 0) : fullHeight * 9 / 16, padding: proxy.safeAreaInsets)
                        .frame(maxWidth: config.maxWidth)
                        .offset(y: max(0, dragOffset))
                        .transition(.move(edge: .bottom))
                        .gesture(dragGesture)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .environment(\.screenPadding, EdgeInsets(top: 0, leading: window.leading, bottom: max(0, window.bottom - keyboardHeight), trailing: window.trailing))
            .environment(\.screenSize, CGSize(width: proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing, height: fullHeight))
            .environment(\.viewInsetsBottom, keyboardHeight)
        }
        .ignoresSafeArea()
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            updateKeyboard(note)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { note in
            updateKeyboard(note, hidden: true)
        }
        .onAppear {
            withAnimation(.timingCurve(0.2, 0, 0, 1, duration: 0.25)) {
                controller.isShown = true
            }
        }
    }

    private func updateKeyboard(_ note: Notification, hidden: Bool = false) {
        let info = note.userInfo ?? [:]
        let end = (info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
        let screenHeight = UIScreen.main.bounds.height
        let height = hidden ? 0 : max(0, screenHeight - end.minY)
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        if duration > 0 {
            withAnimation(.timingCurve(0.17, 0.59, 0.4, 0.77, duration: duration)) { keyboardHeight = height }
        } else {
            keyboardHeight = height
        }
    }

    private func sheet(maxHeight: CGFloat, padding: EdgeInsets) -> some View {
        let background = config.backgroundColor ?? AppGlass.of(colorScheme).sheet
        let shape = UnevenRoundedRectangle(topLeadingRadius: config.topRadius, topTrailingRadius: config.topRadius)
        return VStack(spacing: 0) {
            if config.showDragHandle {
                Capsule()
                    .fill(MaterialScheme.of(colorScheme).onSurfaceVariant.opacity(0.4))
                    .frame(width: 32, height: 4)
                    .padding(.vertical, 22) // luar-skala: pegangan lembar Material, (48 - 4) / 2
            }
            content()
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: maxHeight, alignment: .bottom)
        .background(background, in: shape)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard config.enableDrag else { return }
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                guard config.enableDrag else { return }
                let velocity = value.predictedEndTranslation.height - value.translation.height
                if value.translation.height > sheetHeight * 0.5 || velocity > 350 {
                    controller.pop()
                } else {
                    withAnimation(.easeOut(duration: 0.2)) { dragOffset = 0 }
                }
            }
    }
}

private struct DialogContainer<Content: View>: View {
    let config: DialogConfig
    let controller: ModalController
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                config.barrierColor
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if config.barrierDismissible { controller.pop() }
                    }
                content()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.screenPadding, proxy.safeAreaInsets)
            .environment(\.screenSize, CGSize(width: proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing, height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom))
        }
        .opacity(controller.isShown ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.15)) {
                controller.isShown = true
            }
        }
    }
}

private struct FullScreenContainer<Content: View>: View {
    let controller: ModalController
    let transition: AnyTransition
    let duration: Double
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if controller.isShown {
                    content().transition(transition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.screenPadding, proxy.safeAreaInsets)
        }
        .onAppear {
            withAnimation(.easeOut(duration: duration)) {
                controller.isShown = true
            }
        }
    }
}

struct DialogShell<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color? = nil
    var radius: CGFloat = 28
    var insetHorizontal: CGFloat = 40
    var insetVertical: CGFloat = 24
    var maxWidth: CGFloat = 560
    var minWidth: CGFloat = 280
    var intrinsicWidth = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if intrinsicWidth {
                IntrinsicWidthLayout(minWidth: minWidth, maxWidth: maxWidth) { content() }
            } else {
                content().frame(minWidth: minWidth, maxWidth: maxWidth)
            }
        }
        .background(backgroundColor ?? AppGlass.of(colorScheme).dialog)
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .padding(.horizontal, insetHorizontal)
        .padding(.vertical, insetVertical)
    }
}

struct SheetTapAbsorber: ViewModifier {
    let height: CGFloat

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {}
            content
        }
        .frame(height: height)
    }
}

struct IntrinsicWidthLayout: Layout {
    var minWidth: CGFloat = 0
    var maxWidth: CGFloat = .infinity

    private func width(_ proposal: ProposedViewSize, _ child: LayoutSubview) -> CGFloat {
        let natural = child.sizeThatFits(.unspecified).width
        let available = min(proposal.width ?? .infinity, maxWidth)
        return min(max(natural, minWidth), available)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let w = width(proposal, child)
        let size = child.sizeThatFits(ProposedViewSize(width: w, height: proposal.height))
        return CGSize(width: w, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

struct OverflowBarLayout: Layout {
    var spacing: CGFloat = 8
    var overflowSpacing: CGFloat = 0

    private func sizes(_ maxWidth: CGFloat, _ subviews: Subviews) -> [CGSize] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil)) }
    }

    private func overflows(_ sizes: [CGSize], _ maxWidth: CGFloat) -> Bool {
        sizes.reduce(0) { $0 + $1.width } + spacing * CGFloat(sizes.count - 1) > maxWidth
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        guard let maxWidth = proposal.width, maxWidth.isFinite else {
            let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
            return CGSize(
                width: ideal.reduce(0) { $0 + $1.width } + spacing * CGFloat(ideal.count - 1),
                height: ideal.map(\.height).max() ?? 0
            )
        }
        let s = sizes(maxWidth, subviews)
        if overflows(s, maxWidth) {
            return CGSize(width: maxWidth, height: s.reduce(0) { $0 + $1.height } + overflowSpacing * CGFloat(s.count - 1))
        }
        return CGSize(width: maxWidth, height: s.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let s = sizes(bounds.width, subviews)
        if overflows(s, bounds.width) {
            var y = bounds.minY
            for (i, sub) in subviews.enumerated() {
                sub.place(at: CGPoint(x: bounds.maxX - s[i].width, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: s[i].width, height: s[i].height))
                y += s[i].height + overflowSpacing
            }
            return
        }
        let total = s.reduce(0) { $0 + $1.width } + spacing * CGFloat(s.count - 1)
        let maxHeight = s.map(\.height).max() ?? 0
        var x = bounds.maxX - total
        for (i, sub) in subviews.enumerated() {
            sub.place(at: CGPoint(x: x, y: bounds.minY + (maxHeight - s[i].height) / 2), anchor: .topLeading, proposal: ProposedViewSize(width: s[i].width, height: s[i].height))
            x += s[i].width + spacing
        }
    }
}

struct AlertDialogView<Title: View, Body: View, Actions: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color? = nil
    var radius: CGFloat = 28
    @ViewBuilder let title: () -> Title
    @ViewBuilder let content: () -> Body
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        DialogShell(backgroundColor: backgroundColor, radius: radius, maxWidth: .infinity, intrinsicWidth: true) {
            VStack(alignment: .leading, spacing: 0) {
                title()
                    .replaceDefaultTextStyle(TextStyle.headlineSmall.copyWith(color: scheme.onSurface))
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 16)
                content()
                    .replaceDefaultTextStyle(TextStyle.bodyMedium.copyWith(color: scheme.onSurfaceVariant))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                OverflowBarLayout { actions() }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension UIResponder {
    private static weak var captured: UIResponder?

    static func currentFirstResponder() -> UIResponder? {
        captured = nil
        UIApplication.shared.sendAction(#selector(captureFirstResponder), to: nil, from: nil, for: nil)
        return captured
    }

    @objc private func captureFirstResponder() {
        UIResponder.captured = self
    }
}
