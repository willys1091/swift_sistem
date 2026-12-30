import SwiftUI
import UIKit
import Observation

@MainActor
final class TooltipGate {
    private var suppressTap = false
    private var entry: OverlayEntry?
    private var bubble: TooltipBubbleModel?
    private var hideWork: DispatchWorkItem?
    private static weak var current: TooltipGate?

    func consumeTap() -> Bool {
        if suppressTap {
            suppressTap = false
            return true
        }
        return false
    }

    func show(message: String, target: CGRect, isDark: Bool) {
        suppressTap = true
        if let other = TooltipGate.current, other !== self { other.removeNow() }
        TooltipGate.current = self
        hideWork?.cancel()
        if bubble != nil { return }
        let model = TooltipBubbleModel()
        bubble = model
        entry = AppOverlay.shared.insert(interactive: false) {
            TooltipBubble(message: message, target: target, isDark: isDark, model: model)
        }
        withAnimation(.linear(duration: 0.15)) { model.visible = true }
    }

    func released() {
        DispatchQueue.main.async { [weak self] in self?.suppressTap = false }
        guard bubble != nil else { return }
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private func hide() {
        guard let model = bubble else { return }
        withAnimation(.linear(duration: 0.075)) { model.visible = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.075) { [weak self] in
            guard let self, self.bubble === model else { return }
            self.removeNow()
        }
    }

    private func removeNow() {
        hideWork?.cancel()
        entry?.remove()
        entry = nil
        bubble = nil
    }
}

private struct TooltipGateKey: EnvironmentKey {
    static let defaultValue: TooltipGate? = nil
}

extension EnvironmentValues {
    var tooltipGate: TooltipGate? {
        get { self[TooltipGateKey.self] }
        set { self[TooltipGateKey.self] = newValue }
    }
}

struct MaterialTooltip<Content: View>: View {
    let message: String
    @ViewBuilder let content: () -> Content

    @Environment(\.colorScheme) private var colorScheme
    @State private var gate = TooltipGate()
    @State private var frame: CGRect = .zero

    var body: some View {
        content()
            .environment(\.tooltipGate, gate)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .gesture(LongPressObserver(
                onBegan: { gate.show(message: message, target: frame, isDark: colorScheme == .dark) },
                onEnded: { gate.released() }
            ))
            .accessibilityLabel(message)
    }
}

private struct LongPressObserver: UIGestureRecognizerRepresentable {
    let onBegan: () -> Void
    let onEnded: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.5
        recognizer.allowableMovement = 18
        recognizer.cancelsTouchesInView = false
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began: onBegan()
        case .ended, .cancelled, .failed: onEnded()
        default: break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }
}

@Observable
private final class TooltipBubbleModel {
    var visible = false
}

private struct TooltipBubble: View {
    let message: String
    let target: CGRect
    let isDark: Bool
    let model: TooltipBubbleModel

    @State private var size: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let screen = proxy.size
            let margin: CGFloat = 10
            let verticalOffset: CGFloat = 24
            let centerY = target.midY
            let fitsBelow = centerY + verticalOffset + size.height <= screen.height - margin
            let y = fitsBelow ? centerY + verticalOffset : centerY - verticalOffset - size.height
            let x: CGFloat = {
                if screen.width - margin * 2 < size.width {
                    return (screen.width - size.width) / 2
                }
                let normalized = min(max(target.midX, margin + size.width / 2), screen.width - margin - size.width / 2)
                return normalized - size.width / 2
            }()
            Text(message)
                .style(TextStyle.bodyMedium.copyWith(fontSize: AppFontSize.body, color: isDark ? Colors.black : Colors.white))
                .padding(.symmetric(horizontal: 16, vertical: 4))
                .frame(minHeight: 32)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isDark ? Color.white.withValues(alpha: 0.9) : Color(hex: 0xFF616161).withValues(alpha: 0.9))
                )
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                .offset(x: x, y: y)
                .opacity(model.visible && size != .zero ? 1 : 0)
        }
        .ignoresSafeArea()
    }
}
