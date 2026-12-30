import SwiftUI
import UIKit

struct SubTaskSwipeActionTile: View {
    let child: AnyView
    var footer: AnyView? = nil
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    let enabled: Bool
    let cardColor: Color
    let borderColor: Color
    var showBorder: Bool = true

    @Environment(\.screenSize) private var screenSize
    @Environment(\.colorScheme) private var colorScheme

    @State private var offset: CGFloat = 0
    @State private var animFrom: CGFloat = 0
    @State private var ctrlValue: Double = 0
    @State private var run: SubTaskSwipeRun?
    @State private var generation = 0
    @State private var thresholdHit = false

    private static let triggerAt: CGFloat = 72.0
    private static let pullFraction: CGFloat = 1.0
    private static let labelMinReveal: CGFloat = 40.0
    private static let duration: Double = 0.32
    private static var swipeHintDone = false

    private var maxPull: CGFloat { screenSize.width * Self.pullFraction }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: run == nil)) { context in
            container(currentOffset(at: context.date))
        }
        .gesture(SubTaskHorizontalDrag(
            onStart: onDragStart,
            onUpdate: onDragUpdate,
            onEnd: onDragEnd
        ))
        .task {
            guard !Self.swipeHintDone, onEdit != nil else { return }
            Self.swipeHintDone = true
            do {
                try await Task.sleep(for: .milliseconds(900))
            } catch {
                return
            }
            animFrom = 26.0
            setControllerValue(1.0)
            animate(from: 1.0, to: 0.0, thenForward: true)
        }
    }

    @ViewBuilder
    private func container(_ off: CGFloat) -> some View {
        if showBorder {
            GlassSurface(borderRadius: .circular(12), fill: cardColor) {
                stack(off)
            }
        } else {
            stack(off)
                .clipped()
        }
    }

    private func stack(_ off: CGFloat) -> some View {
        let coverColor = Color.alphaBlend(cardColor, AppGlass.of(colorScheme).page)
        let reveal = abs(off)
        let isEdit = off > 0
        let isActive = reveal > 0
        let showLabel = reveal >= Self.labelMinReveal

        return VStack(alignment: .leading, spacing: 0) {
            child
            if let footer { footer }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isActive ? coverColor : Colors.transparent)
        .offset(x: off)
        .background {
            if isActive {
                isEdit ? AppColors.primary : AppColors.error
            }
        }
        .overlay(alignment: isEdit ? .leading : .trailing) {
            if isActive && showLabel {
                if isEdit {
                    SubTaskSwipeScaleDown {
                        actionLabel(icon: Icons.edit_rounded, label: L10n.subTaskActionEdit)
                    }
                    .frame(width: reveal)
                    .frame(maxHeight: .infinity)
                    .clipped()
                } else {
                    SubTaskSwipeScaleDown {
                        actionLabel(icon: Icons.delete_rounded, label: L10n.delete)
                    }
                    .frame(width: reveal)
                    .frame(maxHeight: .infinity)
                    .clipped()
                }
            }
        }
        .overlay {
            if !isActive {
                ZStack {
                    if onEdit != nil {
                        UnevenRoundedRectangle(bottomTrailingRadius: 2, topTrailingRadius: 2)
                            .fill(AppColors.primary.withValues(alpha: 0.20))
                            .frame(width: 3)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                    if onDelete != nil {
                        UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 2)
                            .fill(AppColors.error.withValues(alpha: 0.20))
                            .frame(width: 3)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .clipped()
    }

    private func actionLabel(icon: IconData, label: String) -> some View {
        VStack(spacing: 0) {
            Icon(icon, size: 22, color: .white)
            Spacer().frame(height: 4)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: .white))
        }
    }

    private func offsetFor(_ value: Double) -> CGFloat {
        let t = MaterialCurves.easeOutCubic(value)
        return animFrom * CGFloat(1.0 - t)
    }

    private func controllerValue(at date: Date) -> Double {
        guard let run else { return ctrlValue }
        let elapsed = date.timeIntervalSince(run.start)
        let progress = min(max(elapsed / Self.duration, 0), 1)
        return run.from + (run.to - run.from) * progress
    }

    private func currentOffset(at date: Date) -> CGFloat {
        guard run != nil else { return offset }
        return offsetFor(controllerValue(at: date))
    }

    private func setControllerValue(_ value: Double) {
        ctrlValue = value
        offset = offsetFor(value)
    }

    private func stopController() {
        guard run != nil else { return }
        let value = controllerValue(at: Date())
        run = nil
        generation += 1
        setControllerValue(value)
    }

    private func animate(from: Double, to: Double, thenForward: Bool = false) {
        generation += 1
        let gen = generation
        run = SubTaskSwipeRun(from: from, to: to, start: Date())
        Task {
            try? await Task.sleep(for: .seconds(Self.duration))
            guard gen == generation, run != nil else { return }
            run = nil
            setControllerValue(to)
            if thenForward {
                animate(from: 0.0, to: 1.0)
            }
        }
    }

    private func onDragStart() {
        if !enabled { return }
        stopController()
    }

    private func onDragUpdate(_ dx: CGFloat) {
        if !enabled { return }
        let prevAbs = abs(offset)
        let minOffset: CGFloat = onDelete != nil ? -maxPull : 0.0
        let maxOffset: CGFloat = onEdit != nil ? maxPull : 0.0
        offset = (offset + dx).clamp(minOffset, maxOffset)
        let currAbs = abs(offset)
        if !thresholdHit && prevAbs < Self.triggerAt && currAbs >= Self.triggerAt {
            thresholdHit = true
            HapticFeedback.mediumImpact()
        } else if thresholdHit && currAbs < Self.triggerAt {
            thresholdHit = false
        }
    }

    private func onDragEnd() {
        if !enabled { return }
        thresholdHit = false
        if offset >= Self.triggerAt, let onEdit {
            springBack()
            onEdit()
        } else if offset <= -Self.triggerAt, let onDelete {
            springBack()
            onDelete()
        } else {
            springBack()
        }
    }

    private func springBack() {
        stopController()
        animFrom = offset
        setControllerValue(0)
        animate(from: 0.0, to: 1.0)
    }
}

private struct SubTaskSwipeRun: Equatable {
    let from: Double
    let to: Double
    let start: Date
}

private struct SubTaskSwipeScaleDown<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var natural: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let scale: CGFloat = natural.width > 0 && natural.height > 0
                ? min(1, proxy.size.width / natural.width, proxy.size.height / natural.height)
                : 1
            content()
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { natural = $0 }
                .scaleEffect(scale)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

private struct SubTaskHorizontalDrag: UIGestureRecognizerRepresentable {
    let onStart: () -> Void
    let onUpdate: (CGFloat) -> Void
    let onEnd: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            recognizer.setTranslation(.zero, in: recognizer.view)
            onStart()
        case .changed:
            let dx = recognizer.translation(in: recognizer.view).x
            recognizer.setTranslation(.zero, in: recognizer.view)
            onUpdate(dx)
        case .ended, .cancelled:
            onEnd()
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let t = pan.translation(in: pan.view)
            return abs(t.x) > abs(t.y)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            otherGestureRecognizer.view is UIScrollView && otherGestureRecognizer is UIPanGestureRecognizer
        }
    }
}
