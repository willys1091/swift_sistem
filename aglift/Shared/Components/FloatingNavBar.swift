import SwiftUI

enum NavItem: Int {
    case home, approval, add, myTask, account

    var order: Int {
        switch self {
        case .home: return 0
        case .approval: return 1
        case .add: return 2
        case .myTask: return 3
        case .account: return 4
        }
    }
}

struct FloatingNavBar: View {
    @Environment(\.colorScheme) private var colorScheme
    let current: NavItem
    let onTap: (NavItem) -> Void
    var isAddOpen = false
    var approvalBadge = 0

    private static let addBtnWidth: CGFloat = 58
    private static let barHeight: CGFloat = 68
    private static let pillHeight: CGFloat = 42
    private static let duration: Double = 0.58

    @State private var fromLeft: CGFloat = 0
    @State private var fromRight: CGFloat = 0
    @State private var toLeft: CGFloat = 0
    @State private var toRight: CGFloat = 0
    @State private var movingRight = true
    @State private var startDate: Date = .distantPast
    @State private var lastWidth: CGFloat = 0
    @State private var displayed: NavItem = .home

    var body: some View {
        let isDark = colorScheme == .dark
        GlassSurface(
            height: Self.barHeight,
            borderRadius: .circular(34),
            fill: isDark ? Color(hex: 0x851A1C2A) : Color(hex: 0x73FFFFFF),
            blur: 30
        ) {
            GeometryReader { proxy in
                let width = proxy.size.width
                TimelineView(.animation(paused: Date().timeIntervalSince(startDate) > Self.duration + 0.05)) { context in
                    let state = pillState(at: context.date, width: width)
                    content(state: state, width: width)
                }
                .onAppear { initPill(width) }
                .onChange(of: width) { _, newWidth in initPill(newWidth) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
        .onChange(of: current) { old, new in
            if new != .add && old != .add {
                animate(from: old, to: new)
            } else if new != .add {
                snap(to: new)
            }
        }
    }

    private struct PillState {
        let left: CGFloat
        let right: CGFloat
        let scaleY: CGFloat
    }

    private func regularItemWidth(_ total: CGFloat) -> CGFloat { (total - Self.addBtnWidth) / 4 }

    private func pillWidth(_ total: CGFloat) -> CGFloat { regularItemWidth(total) * 0.72 }

    private func leftFor(_ item: NavItem, total: CGFloat) -> CGFloat {
        let w = regularItemWidth(total)
        let offset = (w - pillWidth(total)) / 2
        switch item {
        case .home: return offset
        case .approval: return w + offset
        case .myTask: return w * 2 + Self.addBtnWidth + offset
        case .account: return w * 3 + Self.addBtnWidth + offset
        case .add: return 0
        }
    }

    private func initPill(_ width: CGFloat) {
        guard width > 0 else { return }
        let item = current == .add ? displayed : current
        let left = leftFor(item, total: width)
        fromLeft = left
        toLeft = left
        fromRight = left + pillWidth(width)
        toRight = fromRight
        startDate = .distantPast
        lastWidth = width
        displayed = item
    }

    private func snap(to item: NavItem) {
        guard lastWidth > 0 else { return }
        let left = leftFor(item, total: lastWidth)
        fromLeft = left
        toLeft = left
        fromRight = left + pillWidth(lastWidth)
        toRight = fromRight
        startDate = .distantPast
        displayed = item
    }

    private func animate(from: NavItem, to: NavItem) {
        guard lastWidth > 0 else { return }
        let now = Date()
        let state = pillState(at: now, width: lastWidth)
        fromLeft = state.left
        fromRight = state.right
        toLeft = leftFor(to, total: lastWidth)
        toRight = toLeft + pillWidth(lastWidth)
        movingRight = to.order > from.order
        startDate = now
        displayed = to
    }

    private func pillState(at date: Date, width: CGFloat) -> PillState {
        let raw = date.timeIntervalSince(startDate) / Self.duration
        let t = raw.clamp(0, 1)
        if t >= 1 {
            return PillState(left: toLeft, right: toRight, scaleY: 1)
        }
        let fast = MaterialCurves.interval(0, 0.40, t, { MaterialCurves.cubic(0.23, 1.0, 0.32, 1.0, $0) })
        let slow = MaterialCurves.interval(0.22, 1.0, t, MaterialCurves.easeOutCubic)
        let left: CGFloat
        let right: CGFloat
        if movingRight {
            right = fromRight + (toRight - fromRight) * fast
            left = fromLeft + (toLeft - fromLeft) * slow
        } else {
            left = fromLeft + (toLeft - fromLeft) * fast
            right = fromRight + (toRight - fromRight) * slow
        }
        let curved = MaterialCurves.cubic(0.445, 0.05, 0.55, 0.95, t)
        let scaleY: CGFloat
        if curved < 0.10 {
            scaleY = 1.0 + (0.78 - 1.0) * (curved / 0.10)
        } else if curved < 0.62 {
            scaleY = 0.78 + (1.08 - 0.78) * ((curved - 0.10) / 0.52)
        } else {
            scaleY = 1.08 + (1.0 - 1.08) * ((curved - 0.62) / 0.38)
        }
        return PillState(left: left, right: right, scaleY: scaleY)
    }

    private func content(state: PillState, width: CGFloat) -> some View {
        let w = regularItemWidth(width)
        let addPhysicalLeft = 2 * w
        let addPhysicalRight = addPhysicalLeft + Self.addBtnWidth
        let overlapL = state.left.clamp(addPhysicalLeft, addPhysicalRight)
        let overlapR = state.right.clamp(addPhysicalLeft, addPhysicalRight)
        let overlapRatio = ((overlapR - overlapL) / Self.addBtnWidth).clamp(0, 1)
        let addBtnScale = 1.0 - 0.24 * overlapRatio
        let effectiveCurrent: NavItem = isAddOpen ? .add : current

        return ZStack(alignment: .topLeading) {
            Capsule()
                .fill(LinearGradient(
                    stops: [
                        .init(color: AppColors.primaryLight, location: 0),
                        .init(color: AppColors.primary, location: 0.5),
                        .init(color: AppColors.primaryDark, location: 1),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .boxShadow([
                    BoxShadow(color: AppColors.primary.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: -2, offset: .offset(0, 6)),
                    BoxShadow(color: AppColors.primaryLight.withValues(alpha: 0.3), blurRadius: 8, offset: .offset(0, 2)),
                ])
                .frame(width: max(0, state.right - state.left), height: Self.pillHeight)
                .scaleEffect(x: 1, y: state.scaleY)
                .offset(x: state.left, y: (Self.barHeight - Self.pillHeight) / 2)
                .opacity(isAddOpen ? 0 : 1)
                .animation(.flutterEaseOut(0.22), value: isAddOpen)

            HStack(spacing: 0) {
                NavIcon(icon: Icons.home_rounded, item: .home, current: effectiveCurrent, onTap: handleTap)
                NavIcon(icon: Icons.pending_actions_rounded, item: .approval, current: effectiveCurrent, onTap: handleTap, badge: approvalBadge)
                AddButton(onTap: { handleTap(.add) }, isOpen: isAddOpen, liquidScale: addBtnScale)
                NavIcon(icon: Icons.task_alt_rounded, item: .myTask, current: effectiveCurrent, onTap: handleTap)
                NavIcon(icon: Icons.person_rounded, item: .account, current: effectiveCurrent, onTap: handleTap)
            }
            .frame(height: Self.barHeight)
        }
        .frame(width: width, height: Self.barHeight, alignment: .topLeading)
    }

    private func handleTap(_ item: NavItem) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onTap(item)
    }
}

private struct NavIcon: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let item: NavItem
    let current: NavItem
    let onTap: (NavItem) -> Void
    var badge = 0

    var body: some View {
        let isActive = current == item
        Button {
            onTap(item)
        } label: {
            ZStack {
                Icon(icon, size: 22, color: isActive ? .white : AppGlass.of(colorScheme).ink2)
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text(badge > 99 ? "99+" : "\(badge)")
                                .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: .white, letterSpacing: 0, height: 1.2))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .padding(1.2)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(AppColors.error)
                                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.white.withValues(alpha: 0.9), lineWidth: 1.2))
                                )
                                .fixedSize()
                                // Padanan Positioned(top: -5, right: -7) di Flutter. alignmentGuide di
                                // dalam overlay tidak berpengaruh, jadi lencana dulu menutupi ikon.
                                .offset(x: 7, y: -5)
                        }
                    }
                    .scaleEffect(isActive ? 1.15 : 1.0)
                    .animation(.easeOutCubic(0.26), value: isActive)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct AddButton: View {
    let onTap: () -> Void
    let isOpen: Bool
    var liquidScale: CGFloat = 1

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        stops: [
                            .init(color: AppColors.accent, location: 0),
                            .init(color: AppColors.primary, location: 0.5),
                            .init(color: AppColors.primaryDark, location: 1),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .shadowLayers(Circle(), [
                        BoxShadow(color: (isOpen ? Color(hex: 0xFFD32F2F) : AppColors.primary).withValues(alpha: 0.55), blurRadius: 18, spreadRadius: -2, offset: .offset(0, 7)),
                    ])
                Circle()
                    .fill(LinearGradient(colors: [Color(hex: 0xFFFF6B6B), Color(hex: 0xFFD32F2F)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(isOpen ? 1 : 0)
                Icon(Icons.add_rounded, size: 28, color: .white)
                    .rotationEffect(.degrees(isOpen ? 45 : 0))
            }
            .frame(width: 50, height: 50)
            .contentShape(Circle())
            .animation(.easeOutCubic(0.38), value: isOpen)
            .scaleEffect(liquidScale)
        }
        .buttonStyle(.plain)
        .frame(width: 58)
        .frame(maxHeight: .infinity)
    }
}
