import SwiftUI
import Observation

enum SnackBarBehavior {
    case floating
    case fixed
}

struct SnackBar: Identifiable {
    let id = UUID()
    var content: AnyView
    var backgroundColor: Color? = nil
    var behavior: SnackBarBehavior = .floating
    var margin: EdgeInsets = EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16)
    var radius: CGFloat = 12
    var duration: Double = 4
    var action: SnackBarAction? = nil

    init<V: View>(
        backgroundColor: Color? = nil,
        behavior: SnackBarBehavior = .floating,
        margin: EdgeInsets = EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16),
        radius: CGFloat = 12,
        duration: Double = 4,
        action: SnackBarAction? = nil,
        @ViewBuilder content: () -> V
    ) {
        self.content = AnyView(content())
        self.backgroundColor = backgroundColor
        self.behavior = behavior
        self.margin = margin
        self.radius = radius
        self.duration = duration
        self.action = action
    }

    init(message: String, backgroundColor: Color? = nil, duration: Double = 4) {
        self.init(backgroundColor: backgroundColor, duration: duration) {
            Text(message).style(nil)
        }
    }
}

struct SnackBarAction {
    let label: String
    var textColor: Color? = nil
    let onPressed: () -> Void
}

@Observable
final class ScaffoldMessenger {
    static let shared = ScaffoldMessenger()

    var current: SnackBar?
    @ObservationIgnored private var queue: [SnackBar] = []
    @ObservationIgnored private var hideTask: Task<Void, Never>?

    var bottomInset: CGFloat = 0

    private init() {}

    func showSnackBar(_ snackBar: SnackBar) {
        if current == nil {
            present(snackBar)
        } else {
            queue.append(snackBar)
        }
    }

    func clearSnackBars() {
        queue.removeAll()
        hideTask?.cancel()
        withAnimation(.easeOut(duration: 0.15)) { current = nil }
        AppOverlay.shared.refreshVisibility()
    }

    func hideCurrentSnackBar() {
        hideTask?.cancel()
        withAnimation(.easeIn(duration: 0.25)) { current = nil }
        AppOverlay.shared.refreshVisibility()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.next()
        }
    }

    private func present(_ snackBar: SnackBar) {
        withAnimation(.easeOut(duration: 0.25)) { current = snackBar }
        AppOverlay.shared.refreshVisibility()
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(snackBar.duration))
            guard !Task.isCancelled else { return }
            self?.hideCurrentSnackBar()
        }
    }

    private func next() {
        guard current == nil, !queue.isEmpty else { return }
        present(queue.removeFirst())
    }
}

struct PageSnackBarHost: View {
    @State private var snackbars = ScaffoldMessenger.shared

    var body: some View {
        SnackBarLayer(messenger: snackbars)
    }
}

struct SnackBarLayer: View {
    @Environment(\.colorScheme) private var colorScheme
    let messenger: ScaffoldMessenger

    var body: some View {
        VStack {
            Spacer()
            if let bar = messenger.current {
                let scheme = MaterialScheme.of(colorScheme)
                // Bar berlatar warna (galat / berhasil / peringatan) selalu berteks putih. Teks bawaan
                // SnackBar mengikuti tema: onInverseSurface gelap di tema gelap, hanya 2,6:1 di atas
                // errorStrong. Di Flutter putihnya disetel di tiap pemanggilan (SnackBar M3 tidak
                // memutihkan isinya); di sini cukup sekali untuk semua bar.
                let ink = bar.backgroundColor == nil ? scheme.onInverseSurface : Color.white
                HStack(spacing: 0) {
                    bar.content
                        .replaceDefaultTextStyle(TextStyle.bodyMedium.copyWith(color: ink))
                        .iconTheme(color: ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                    if let action = bar.action {
                        Button {
                            action.onPressed()
                            messenger.hideCurrentSnackBar()
                        } label: {
                            Text(action.label).style(TextStyle.labelLarge.copyWith(color: action.textColor ?? Color(hex: 0xFFC8BFFF)))
                        }
                        .padding(.leading, 8)
                    }
                }
                .padding(.horizontal, 16)
                .background(bar.backgroundColor ?? scheme.inverseSurface)
                .clipShape(RoundedRectangle(cornerRadius: bar.behavior == .floating ? bar.radius : 0))
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                .padding(bar.behavior == .floating ? bar.margin : EdgeInsets())
                .padding(.bottom, messenger.bottomInset)
                .transition(.opacity.combined(with: .offset(y: 12)))
                .id(bar.id)
                .onTapGesture { }
            }
        }
    }
}

enum ToastGravity {
    case top, center, bottom
}

struct ToastData: Identifiable {
    let id = UUID()
    let msg: String
    let gravity: ToastGravity
    let backgroundColor: Color?
    let textColor: Color?
    let fontSize: CGFloat?
    let seconds: Int
}

struct ActiveToast: Identifiable {
    let data: ToastData
    var visible = false
    var id: UUID { data.id }
}

enum Toast {
    case lengthShort
    case lengthLong
}

@Observable
final class Fluttertoast {
    static let shared = Fluttertoast()

    var active: [ActiveToast] = []
    @ObservationIgnored private var timers: [UUID: Task<Void, Never>] = [:]

    private init() {}

    static func showToast(
        msg: String,
        toastLength: Toast = .lengthShort,
        timeInSecForIosWeb: Int = 1,
        gravity: ToastGravity = .bottom,
        backgroundColor: Color? = nil,
        textColor: Color? = nil,
        fontSize: CGFloat? = nil
    ) {
        let toast = ToastData(
            msg: msg,
            gravity: gravity,
            backgroundColor: backgroundColor,
            textColor: textColor,
            fontSize: fontSize,
            seconds: min(10, max(1, timeInSecForIosWeb))
        )
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            shared.present(toast)
        }
    }

    static func cancel() {
        for toast in shared.active { shared.hide(toast.id) }
    }

    private func present(_ toast: ToastData) {
        active.append(ActiveToast(data: toast))
        AppOverlay.shared.refreshVisibility()
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.2)) { self.setVisible(toast.id, true) }
        }
        timers[toast.id] = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200 + toast.seconds * 1000))
            guard !Task.isCancelled else { return }
            self?.hide(toast.id)
        }
    }

    func hide(_ id: UUID) {
        timers[id]?.cancel()
        timers[id] = nil
        guard active.contains(where: { $0.id == id }) else { return }
        withAnimation(.easeIn(duration: 0.2)) { setVisible(id, false) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self else { return }
            self.active.removeAll { $0.id == id }
            AppOverlay.shared.refreshVisibility()
        }
    }

    private func setVisible(_ id: UUID, _ value: Bool) {
        if let i = active.firstIndex(where: { $0.id == id }) { active[i].visible = value }
    }
}

struct ToastLayer: View {
    let toasts: Fluttertoast

    var body: some View {
        let window = Presenter.windowSafeAreaInsets()
        GeometryReader { proxy in
            ZStack {
                ForEach(toasts.active) { toast in
                    ToastBubble(toast: toast.data, maxWidth: proxy.size.width * 0.8)
                        .opacity(toast.visible ? 1 : 0)
                        .onTapGesture { toasts.hide(toast.id) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(toast.data.gravity))
                        .padding(.top, toast.data.gravity == .top ? 10 + window.top : 0)
                        .padding(.bottom, toast.data.gravity == .bottom ? 10 + window.bottom : 0)
                }
            }
        }
        .ignoresSafeArea()
    }

    private func alignment(_ gravity: ToastGravity) -> Alignment {
        switch gravity {
        case .top: return .top
        case .center: return .center
        case .bottom: return .bottom
        }
    }
}

private struct ToastBubble: View {
    let toast: ToastData
    let maxWidth: CGFloat

    var body: some View {
        IntrinsicWidthLayout(maxWidth: maxWidth) {
            Text(toast.msg)
                .font(.system(size: toast.fontSize ?? 16))
                .foregroundStyle(toast.textColor ?? .white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
            .background((toast.backgroundColor ?? Color.black).clipShape(RoundedRectangle(cornerRadius: 10)))
            .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}
