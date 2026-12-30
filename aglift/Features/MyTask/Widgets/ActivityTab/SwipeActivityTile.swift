import SwiftUI
import UIKit

private var activitySwipeHintDone = false

struct SwipeActivityTile<Content: View>: View {
    let onTap: () -> Void
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    let cardColor: Color
    let borderColor: Color
    let indicatorColor: Color
    @ViewBuilder let child: () -> Content

    @Environment(\.screenSize) private var screenSize
    @Environment(\.colorScheme) private var colorScheme

    @State private var offset: CGFloat = 0
    @State private var animFrom: CGFloat = 0
    @State private var ctrlValue: Double = 0
    @State private var run: ActivitySwipeRun?
    @State private var generation = 0
    @State private var thresholdHit = false

    private let triggerAt: CGFloat = 72.0
    private let pullFraction: CGFloat = 1.0
    private let labelMinReveal: CGFloat = 40.0
    private let duration: Double = 0.32

    private var maxPull: CGFloat { screenSize.width * pullFraction }

    init(
        onTap: @escaping () -> Void,
        onEdit: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil,
        cardColor: Color,
        borderColor: Color,
        indicatorColor: Color,
        @ViewBuilder child: @escaping () -> Content
    ) {
        self.onTap = onTap
        self.onEdit = onEdit
        self.onDelete = onDelete
        self.cardColor = cardColor
        self.borderColor = borderColor
        self.indicatorColor = indicatorColor
        self.child = child
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: run == nil)) { context in
            card(currentOffset(at: context.date))
        }
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .gesture(ActivityHorizontalDrag(
            onStart: onDragStart,
            onUpdate: onDragUpdate,
            onEnd: onDragEnd
        ))
        .task {
            guard !activitySwipeHintDone && onEdit != nil else { return }
            activitySwipeHintDone = true
            do {
                try await Task.sleep(nanoseconds: 800_000_000)
            } catch {
                return
            }
            animFrom = 28.0
            setControllerValue(1.0)
            animate(from: 1.0, to: 0.0, thenForward: true)
        }
    }

    private func card(_ off: CGFloat) -> some View {
        let coverColor = Color.alphaBlend(cardColor, AppGlass.of(colorScheme).page)
        let reveal = abs(off)
        let isEdit = off > 0
        let isActive = reveal > 0
        let showLabel = reveal >= labelMinReveal

        return GlassSurface(borderRadius: .circular(12), fill: cardColor, outline: borderColor) {
            child()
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
                            actionLabel(icon: Icons.edit_rounded, label: L10n.subTaskActionEdit)
                                .fixedSize()
                                .frame(width: reveal)
                                .frame(maxHeight: .infinity)
                                .clipped()
                        } else {
                            actionLabel(icon: Icons.delete_rounded, label: L10n.delete)
                                .fixedSize()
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
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(indicatorColor.withValues(alpha: 0.30))
                                    .frame(width: 3)
                                    .padding(.vertical, 6)
                                    .padding(.leading, 3) // luar-skala: Flutter Positioned(left: 3)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            }
                            if onDelete != nil {
                                UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 2)
                                    .fill(AppColors.error.withValues(alpha: 0.25))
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
    }

    private func actionLabel(icon: IconData, label: String) -> some View {
        VStack(alignment: .center, spacing: 0) {
            Icon(icon, size: 22, color: Colors.white)
            Spacer().frame(height: 4)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: Colors.white))
        }
    }

    private func offsetFor(_ value: Double) -> CGFloat {
        let t = MaterialCurves.easeOutCubic(value)
        return animFrom * CGFloat(1.0 - t)
    }

    private func controllerValue(at date: Date) -> Double {
        guard let run else { return ctrlValue }
        let elapsed = date.timeIntervalSince(run.start)
        let total = duration * abs(run.to - run.from)
        let progress = total > 0 ? min(max(elapsed / total, 0), 1) : 1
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
        run = ActivitySwipeRun(from: from, to: to, start: Date())
        let total = duration * abs(to - from)
        Task {
            try? await Task.sleep(nanoseconds: UInt64(total * 1_000_000_000))
            guard gen == generation, run != nil else { return }
            run = nil
            setControllerValue(to)
            if thenForward {
                animate(from: 0.0, to: 1.0)
            }
        }
    }

    private func onDragStart() {
        stopController()
    }

    private func onDragUpdate(_ dx: CGFloat) {
        let prevAbs = abs(offset)
        let minOffset: CGFloat = onDelete != nil ? -maxPull : 0.0
        let maxOffset: CGFloat = onEdit != nil ? maxPull : 0.0
        offset = (offset + dx).clamp(minOffset, maxOffset)
        let currAbs = abs(offset)
        if !thresholdHit && prevAbs < triggerAt && currAbs >= triggerAt {
            thresholdHit = true
            HapticFeedback.mediumImpact()
        } else if thresholdHit && currAbs < triggerAt {
            thresholdHit = false
        }
    }

    private func onDragEnd() {
        thresholdHit = false
        if offset >= triggerAt, let onEdit {
            springBack()
            onEdit()
        } else if offset <= -triggerAt, let onDelete {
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

private struct ActivitySwipeRun: Equatable {
    let from: Double
    let to: Double
    let start: Date
}

private struct ActivityHorizontalDrag: UIGestureRecognizerRepresentable {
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
