import SwiftUI
import UIKit

@Observable
final class SubTaskExpandStore {
    static let shared = SubTaskExpandStore()

    var expanded: [Int: Set<Int>] = [:]

    func set(_ taskId: Int) -> Set<Int> { expanded[taskId] ?? [] }

    func update(_ taskId: Int, _ change: (inout Set<Int>) -> Void) {
        var value = expanded[taskId] ?? []
        change(&value)
        expanded[taskId] = value
    }
}

@Observable
final class SubTaskDragState {
    var dragging: SubTaskModel?
    var location: CGPoint = .zero
    var anchorX: CGFloat?
    var hoverGapKey: String?

    @ObservationIgnored var gapFrames: [String: (frame: CGRect, index: Int, parentId: Int?)] = [:]
    @ObservationIgnored weak var scrollView: UIScrollView?
    @ObservationIgnored var autoScrollTimer: Timer?
    @ObservationIgnored var feedbackEntry: OverlayEntry?
}

private final class SubTaskScrollFinderView: UIView {
    var onFound: (UIScrollView?) -> Void = { _ in }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        var view = superview
        while let current = view {
            if let scroll = current as? UIScrollView {
                onFound(scroll)
                return
            }
            view = current.superview
        }
        onFound(nil)
    }
}

private struct SubTaskScrollFinder: UIViewRepresentable {
    let onFound: (UIScrollView?) -> Void

    func makeUIView(context: Context) -> SubTaskScrollFinderView {
        let view = SubTaskScrollFinderView()
        view.isUserInteractionEnabled = false
        view.onFound = onFound
        return view
    }

    func updateUIView(_ uiView: SubTaskScrollFinderView, context: Context) {
        uiView.onFound = onFound
    }
}

struct SubTaskSection: View {
    let taskId: Int
    let isDark: Bool
    var builder: ((AnyView, AnyView) -> AnyView)? = nil

    @Environment(MyTaskViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var perm
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize

    @State private var expandStore = SubTaskExpandStore.shared
    @State private var drag = SubTaskDragState()
    @State private var filter = 0
    @State private var isShowingSheet = false
    @State private var filesFetchTriggered: Set<Int> = []

    private static let maxDepth = 5

    private var expandedIds: Set<Int> { expandStore.set(taskId) }

    private func removeExpandedDescendants(_ parentId: Int, _ all: [SubTaskModel], _ set: inout Set<Int>, _ seen: inout Set<Int>) {
        if !seen.insert(parentId).inserted { return }
        set.remove(parentId)
        for child in all where child.reffId == parentId {
            removeExpandedDescendants(child.id, all, &set, &seen)
        }
    }

    private func toggleExpand(_ subTaskId: Int, _ all: [SubTaskModel]) {
        expandStore.update(taskId) { set in
            if set.contains(subTaskId) {
                var seen = Set<Int>()
                removeExpandedDescendants(subTaskId, all, &set, &seen)
            } else {
                set.insert(subTaskId)
            }
        }
    }

    private func allParentIds(_ all: [SubTaskModel]) -> Set<Int> {
        let childReffIds = Set(all.compactMap(\.reffId))
        return Set(all.map(\.id).filter { childReffIds.contains($0) })
    }

    private func expandAll(_ all: [SubTaskModel]) {
        let ids = allParentIds(all)
        expandStore.update(taskId) { $0.formUnion(ids) }
    }

    private func collapseAll() {
        expandStore.update(taskId) { $0.removeAll() }
    }

    private func startAutoScroll() {
        drag.autoScrollTimer?.invalidate()
        guard drag.scrollView != nil else { return }
        let state = drag
        let screenH = screenSize.height
        state.autoScrollTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { timer in
            MainActor.assumeIsolated {
                guard state.dragging != nil, let scroll = state.scrollView else {
                    timer.invalidate()
                    return
                }
                let zone: CGFloat = 80
                let speed: CGFloat = 7
                let minY = -scroll.adjustedContentInset.top
                let maxY = max(minY, scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom)
                let y = state.location.y
                var offset = scroll.contentOffset
                if y < zone && offset.y > minY {
                    offset.y = min(max(offset.y - speed, minY), maxY)
                    scroll.setContentOffset(offset, animated: false)
                } else if y > screenH - zone && offset.y < maxY {
                    offset.y = min(max(offset.y + speed, minY), maxY)
                    scroll.setContentOffset(offset, animated: false)
                }
            }
        }
    }

    private func showCreateSheet(reffId: Int? = nil) async {
        if isShowingSheet { return }
        isShowingSheet = true
        let p = provider
        let id = taskId
        let dark = isDark
        let usersFuture = Task { await p.fetchSubTaskAvailableUsers(id) }
        let sheet = AppGlass.of(colorScheme).sheet
        await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            useSafeArea: true,
            topRadius: 20
        ) {
            GlassSurface(borderRadius: .vertical(top: 20), fill: sheet, blur: 30, elevated: false) {
                SubTaskCreateSheet(taskId: id, isDark: dark, reffId: reffId, usersFuture: usersFuture)
            }
        }
        isShowingSheet = false
    }

    private func showDetailSheet(_ sub: SubTaskModel) async {
        if isShowingSheet { return }
        isShowingSheet = true
        let id = taskId
        let dark = isDark
        let result = await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear
        ) {
            SubTaskDetailSheet(subTask: sub, taskId: id, isDark: dark)
        }
        isShowingSheet = false
        if (result as? String) == "edit" {
            await showEditSheet(sub)
        }
    }

    private func showEditSheet(_ sub: SubTaskModel) async {
        if isShowingSheet { return }
        isShowingSheet = true
        let p = provider
        let id = taskId
        let dark = isDark
        let usersFuture = Task { await p.fetchSubTaskAvailableUsers(id) }
        let sheet = AppGlass.of(colorScheme).sheet
        await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            useSafeArea: true,
            topRadius: 20
        ) {
            GlassSurface(borderRadius: .vertical(top: 20), fill: sheet, blur: 30, elevated: false) {
                SubTaskEditSheet(taskId: id, isDark: dark, subTask: sub, usersFuture: usersFuture)
            }
        }
        isShowingSheet = false
    }

    private func indentFor(_ depth: Int) -> CGFloat { 14.0 + CGFloat(depth) * 20.0 }

    private func canReorder(_ group: [SubTaskModel], _ task: TaskModel?, _ access: AccessRules, _ locked: Bool) -> Bool {
        !locked
            && filter == 0
            && group.count > 1
            && group.allSatisfy { access.canEditSubTask(task, $0) }
    }

    private func groupFor(_ parentId: Int?, _ all: [SubTaskModel]) -> [SubTaskModel] {
        guard let parentId else { return SubTaskOrder.siblings(all, nil) }
        return SubTaskTree.of(all).childrenOf(parentId)
    }

    private func onDropToGap(_ dragged: SubTaskModel, _ gap: Int, _ group: [SubTaskModel]) {
        guard let from = group.firstIndex(where: { $0.id == dragged.id }) else { return }
        let to = SubTaskOrder.indexForGap(from, gap)
        if to == from { return }
        let p = provider
        let id = taskId
        let fallback = L10n.generalError
        Task {
            let ok = await p.moveSubTask(id, dragged.id, to)
            if !ok { subTaskShowError(p, fallback) }
        }
    }

    private func beginDrag(_ sub: SubTaskModel, _ tree: SubTaskTree, depth: Int) {
        HapticFeedback.mediumImpact()
        drag.dragging = sub
        drag.scrollView?.isScrollEnabled = false
        let feedbackWidth = screenSize.width - 32
        let hasChildren = tree.hasChildren(sub.id)
        let lockedByChildren = tree.hasIncompleteDescendant(sub.id)
        let ghostCount = min(2, tree.childrenOf(sub.id).count)
        let state = drag
        let id = taskId
        let dark = isDark
        let indent = indentFor(depth)
        drag.feedbackEntry = AppOverlay.shared.insert(interactive: false) {
            SubTaskDragFeedback(
                state: state,
                sub: sub,
                taskId: id,
                isDark: dark,
                depth: depth,
                hasChildren: hasChildren,
                lockedByChildren: lockedByChildren,
                indent: indent,
                feedbackWidth: feedbackWidth,
                ghostCount: ghostCount
            )
        }
        startAutoScroll()
    }

    private func updateDrag(_ location: CGPoint) {
        drag.location = location
        guard let dragged = drag.dragging else { return }
        let all = provider.subTasksFor(taskId)
        let hit = drag.gapFrames.first { entry in
            guard entry.value.frame.contains(location) else { return false }
            let group = groupFor(entry.value.parentId, all)
            guard let from = group.firstIndex(where: { $0.id == dragged.id }) else { return false }
            return entry.value.index != from && entry.value.index != from + 1
        }
        setHover(hit?.key)
    }

    private func setHover(_ key: String?) {
        if drag.hoverGapKey != key { drag.hoverGapKey = key }
    }

    private func endDrag() {
        drag.anchorX = nil
        if let dragged = drag.dragging, let key = drag.hoverGapKey, let target = drag.gapFrames[key] {
            drag.hoverGapKey = nil
            onDropToGap(dragged, target.index, groupFor(target.parentId, provider.subTasksFor(taskId)))
        }
        drag.autoScrollTimer?.invalidate()
        drag.autoScrollTimer = nil
        drag.scrollView?.isScrollEnabled = true
        drag.feedbackEntry?.remove()
        drag.feedbackEntry = nil
        drag.dragging = nil
        drag.hoverGapKey = nil
    }

    private func dragHandle(_ sub: SubTaskModel, _ tree: SubTaskTree, depth: Int) -> AnyView {
        let isBeingDragged = drag.dragging?.id == sub.id
        let size: CGFloat = depth == 0 ? 18 : 16
        let idleColor = isDark ? Color.white.withValues(alpha: 0.25) : AppColors.textDisabled.withValues(alpha: 0.5)
        let draggingColor = isDark ? Color.white.withValues(alpha: 0.1) : AppColors.textDisabled.withValues(alpha: 0.15)
        let gesture = LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .onChanged { value in
                if case .second(true, let dragValue) = value {
                    if drag.dragging == nil { beginDrag(sub, tree, depth: depth) }
                    if let dragValue {
                        if drag.anchorX == nil {
                            let start = dragValue.startLocation.x
                            let feedbackWidth = screenSize.width - 32
                            let maxLeft = max(0, screenSize.width - feedbackWidth)
                            drag.anchorX = start - min(max(start, 0), maxLeft)
                        }
                        updateDrag(dragValue.location)
                    }
                }
            }
            .onEnded { _ in
                endDrag()
            }
        return AnyView(
            Icon(Icons.drag_indicator, size: size, color: isBeingDragged ? draggingColor : idleColor)
                .contentShape(Rectangle())
                .gesture(gesture)
        )
    }

    @ViewBuilder
    private func innerTile(_ sub: SubTaskModel, _ tree: SubTaskTree, _ all: [SubTaskModel], depth: Int, handle: AnyView?) -> some View {
        let hasChildren = tree.hasChildren(sub.id)
        let lockedByChildren = tree.hasIncompleteDescendant(sub.id)
        if depth == 0 {
            SubTaskTile(
                subTask: sub,
                taskId: taskId,
                isDark: isDark,
                hasChildren: hasChildren,
                isExpanded: expandedIds.contains(sub.id),
                lockedByChildren: lockedByChildren,
                onToggleExpand: { toggleExpand(sub.id, all) },
                onTap: { Task { await showDetailSheet(sub) } },
                dragHandle: handle
            )
        } else {
            SubTaskChildTile(
                subTask: sub,
                taskId: taskId,
                isDark: isDark,
                indentLeft: indentFor(depth),
                hasChildren: hasChildren,
                isExpanded: expandedIds.contains(sub.id),
                lockedByChildren: lockedByChildren,
                onToggleExpand: { toggleExpand(sub.id, all) },
                onTap: { Task { await showDetailSheet(sub) } },
                dragHandle: handle
            )
        }
    }

    private func draggableItem(
        _ sub: SubTaskModel,
        _ tree: SubTaskTree,
        _ all: [SubTaskModel],
        depth: Int,
        draggable: Bool,
        reserveHandle: Bool,
        footer: AnyView? = nil,
        showBorder: Bool = true,
        overrideCardColor: Color? = nil
    ) -> some View {
        let isBeingDragged = drag.dragging?.id == sub.id
        let access = AccessRules(perm: perm, entity: entityProvider)
        let task = provider.taskFor(taskId)
        let handleSize: CGFloat = depth == 0 ? 18 : 16
        let handle: AnyView? = draggable
            ? dragHandle(sub, tree, depth: depth)
            : reserveHandle
                ? AnyView(Color.clear.frame(width: handleSize, height: handleSize))
                : nil
        let locked = provider.isTaskLocked(taskId)
        let canEdit = access.canEditSubTask(task, sub) && !locked
        let canDelete = access.canDeleteSubTask(task, sub) && !locked
        let p = provider
        let id = taskId
        let deleteAction: (() -> Void)? = canDelete ? {
            Task {
                let confirmed = await CustomAlertDialog.show(
                    title: L10n.subTaskDelete,
                    message: L10n.subTaskDeleteConfirm(sub.title),
                    confirmLabel: L10n.subTaskDelete,
                    cancelLabel: L10n.cancel,
                    confirmColor: AppColors.error
                )
                if confirmed != true { return }
                let ok = await p.deleteSubTask(id, sub.id)
                if !ok { subTaskShowError(p, L10n.generalError) }
            }
        } : nil
        let editAction: (() -> Void)? = canEdit ? { Task { await showEditSheet(sub) } } : nil
        let glass = AppGlass.of(colorScheme)
        return SubTaskSwipeActionTile(
            child: AnyView(innerTile(sub, tree, all, depth: depth, handle: handle)),
            footer: footer,
            onEdit: editAction,
            onDelete: deleteAction,
            enabled: drag.dragging == nil,
            cardColor: overrideCardColor ?? glass.fill,
            borderColor: glass.sep,
            showBorder: showBorder
        )
        .opacity(isBeingDragged ? 0.3 : 1.0)
    }

    private func gapTarget(parentId: Int?, index: Int, group: [SubTaskModel], depth: Int, divColor: Color) -> some View {
        let gapKey = "\(parentId.map { String($0) } ?? "root")_\(index)"
        let isHovered = drag.hoverGapKey == gapKey
        let draggingId = drag.dragging?.id
        let isActive = draggingId != nil && group.contains { $0.id == draggingId }
        let indent = indentFor(depth)
        let state = drag
        return Group {
            if parentId == nil {
                if !isActive {
                    Rectangle()
                        .fill(isHovered ? AppColors.primary.withValues(alpha: 0.6) : divColor)
                        .frame(height: isHovered ? 3 : 1)
                        .animation(.linear(duration: 0.2), value: isHovered)
                        .frame(maxWidth: .infinity)
                        .frame(height: 10)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(AppColors.primary.withValues(alpha: 0.07))
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(AppColors.primary.withValues(alpha: 0.38), lineWidth: 1)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(AppColors.primary.withValues(alpha: 0.65))
                            .frame(width: 36, height: 2.5)
                    }
                    .padding(.vertical, 2)
                    .opacity(isHovered ? 1 : 0)
                    .animation(.linear(duration: 0.18), value: isHovered)
                    .frame(maxWidth: .infinity)
                    .frame(height: isHovered ? 40 : 28)
                    .clipped()
                    .animation(.easeOutCubic(0.22), value: isHovered)
                }
            } else if !isActive {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: index == group.count ? 0 : 8)
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(AppColors.primary.withValues(alpha: 0.6))
                    .frame(height: 3)
                    .padding(.leading, indent)
                    .opacity(isHovered ? 1 : 0)
                    .animation(.linear(duration: 0.15), value: isHovered)
                    .frame(maxWidth: .infinity)
                    .frame(height: isHovered ? 14 : 8)
                    .animation(.easeOutCubic(0.18), value: isHovered)
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            state.gapFrames[gapKey] = (frame, index, parentId)
        }
        .onDisappear { state.gapFrames[gapKey] = nil }
    }

    private func addChildFooter(_ root: SubTaskModel) -> AnyView {
        let ink = AppGlass.of(colorScheme).accentInk(AppColors.primary)
        return AnyView(
            HStack(spacing: 0) {
                Icon(Icons.add_rounded, size: 14, color: ink)
                    .frame(width: 22, height: 22)
                    .background(RoundedRectangle(cornerRadius: 6).fill(AppColors.primary.withValues(alpha: 0.08)))
                Spacer().frame(width: 8)
                Text(L10n.subTaskAddChild)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w500, color: ink))
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets(top: 8, leading: 16, bottom: 10, trailing: 16))
            .contentShape(Rectangle())
            .pressable { Task { await showCreateSheet(reffId: root.id) } }
        )
    }

    @ViewBuilder
    private func accordionGroup(
        _ root: SubTaskModel,
        _ tree: SubTaskTree,
        _ all: [SubTaskModel],
        cardColor: Color,
        borderColor: Color,
        divColor: Color,
        draggable: Bool,
        reserveHandle: Bool
    ) -> some View {
        let hasChildren = tree.hasChildren(root.id)
        let isExpanded = expandedIds.contains(root.id)
        let childrenBg = AppGlass.of(colorScheme).inset
        let accentColor = AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.25)
        let canAddChild = !provider.isTaskLocked(taskId)
            && AccessRules(perm: perm, entity: entityProvider).canAddSubTask(provider.taskFor(taskId))
        if !hasChildren {
            draggableItem(root, tree, all, depth: 0, draggable: draggable, reserveHandle: reserveHandle, footer: canAddChild ? addChildFooter(root) : nil)
        } else {
            GlassSurface(borderRadius: .circular(12)) {
                VStack(alignment: .leading, spacing: 0) {
                    draggableItem(root, tree, all, depth: 0, draggable: draggable, reserveHandle: reserveHandle, showBorder: false)
                    SubTaskAnimatedReveal(isExpanded: isExpanded, duration: 0.3) {
                        VStack(alignment: .leading, spacing: 0) {
                            Rectangle().fill(borderColor).frame(height: 1)
                            childrenSection(root.id, tree, all, cardColor: childrenBg, borderColor: borderColor, divColor: divColor, depth: 1, reserveHandle: reserveHandle)
                        }
                        .background(childrenBg)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(accentColor).frame(width: 3)
                        }
                    }
                    if canAddChild {
                        Rectangle().fill(borderColor).frame(height: 1)
                        addChildFooter(root)
                    }
                }
            }
        }
    }

    private func childrenSection(
        _ parentId: Int,
        _ tree: SubTaskTree,
        _ all: [SubTaskModel],
        cardColor: Color,
        borderColor: Color,
        divColor: Color,
        depth: Int,
        reserveHandle: Bool
    ) -> AnyView {
        if depth > Self.maxDepth { return AnyView(EmptyView()) }
        let group = tree.childrenOf(parentId)
        var children = group
        if filter == 1 { children = children.filter { !$0.isComplete } }
        if filter == 2 { children = children.filter { $0.isComplete } }
        if children.isEmpty { return AnyView(EmptyView()) }
        let draggable = canReorder(
            group,
            provider.taskFor(taskId),
            AccessRules(perm: perm, entity: entityProvider),
            provider.isTaskLocked(taskId)
        )
        let list = children
        return AnyView(
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, child in
                    if filter == 0 {
                        gapTarget(parentId: parentId, index: i, group: group, depth: depth, divColor: divColor)
                    }
                    draggableItem(child, tree, all, depth: depth, draggable: draggable, reserveHandle: reserveHandle, showBorder: false, overrideCardColor: cardColor)
                    if tree.hasChildren(child.id) {
                        SubTaskAnimatedReveal(isExpanded: expandedIds.contains(child.id), duration: 0.24) {
                            childrenSection(child.id, tree, all, cardColor: cardColor, borderColor: borderColor, divColor: divColor, depth: depth + 1, reserveHandle: reserveHandle)
                        }
                    }
                    if i < list.count - 1 {
                        Rectangle().fill(borderColor).frame(height: 1)
                    }
                }
                if filter == 0 {
                    gapTarget(parentId: parentId, index: list.count, group: group, depth: depth, divColor: divColor)
                }
            }
        )
    }

    private func filterPill(_ label: String, _ value: Int) -> some View {
        let selected = filter == value
        let fg: Color = selected ? Color.white : (isDark ? Color.white.withValues(alpha: 0.55) : AppGlass.of(colorScheme).ink2)
        let bg: Color = selected ? AppColors.primary : (isDark ? Color.white.withValues(alpha: 0.06) : AppColors.primary.withValues(alpha: 0.06))
        return Text(label)
            .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w600, color: fg))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(bg))
            .animation(.linear(duration: 0.18), value: selected)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .pressable(haptic: .selection) { filter = value }
    }

    private func prefetchFiles(_ all: [SubTaskModel]) {
        guard !all.isEmpty else { return }
        for sub in all where !filesFetchTriggered.contains(sub.id) && !provider.isSubTaskFilesFetched(taskId, sub.id) {
            filesFetchTriggered.insert(sub.id)
            let p = provider
            let id = taskId
            Task { await p.fetchSubTaskFiles(id, sub.id) }
        }
    }

    private func headerView(_ all: [SubTaskModel], parentIds: Set<Int>, allExpanded: Bool) -> some View {
        let doneCount = all.filter(\.isComplete).count
        let totalCount = all.count
        let progressValue = totalCount > 0 ? Double(doneCount) / Double(totalCount) : 0
        let glass = AppGlass.of(colorScheme)
        let titleColor: Color = isDark ? Color.white.withValues(alpha: 0.7) : glass.ink2
        let unfoldColor: Color = isDark ? Color.white.withValues(alpha: 0.5) : glass.ink2
        let primaryInk = glass.accentInk(AppColors.primary)
        let trackColor: Color = isDark ? Color.white.withValues(alpha: 0.08) : AppColors.primary.withValues(alpha: 0.1)
        let canAddSubTask = !provider.isTaskLocked(taskId)
            && AccessRules(perm: perm, entity: entityProvider).canAddSubTask(provider.taskFor(taskId))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Icon(Icons.checklist_rounded, size: 15, color: glass.ink2)
                Spacer().frame(width: 6)
                Text(L10n.subTasksTitle)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: titleColor, letterSpacing: 0.3))
                if !all.isEmpty {
                    Spacer().frame(width: 6)
                    Text("\(doneCount)/\(totalCount)")
                        .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: primaryInk))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 10).fill(AppColors.primary.withValues(alpha: 0.12)))
                }
                if !all.isEmpty && !parentIds.isEmpty {
                    Spacer().frame(width: 6)
                    Icon(allExpanded ? Icons.unfold_less_rounded : Icons.unfold_more_rounded, size: 15, color: unfoldColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100))
                        // Area sentuh diperluas (dulu 31 x 23 pt); gambar tombolnya tetap.
                        .padding(.vertical, 8)
                        .padding(.trailing, 12)
                        .contentShape(Rectangle())
                        .pressable {
                            if allExpanded { collapseAll() } else { expandAll(all) }
                        }
                }
                Spacer(minLength: 0)
                if canAddSubTask {
                    HStack(spacing: 2) {
                        Icon(Icons.add_rounded, size: 14, color: primaryInk)
                        Text(L10n.subTaskAdd)
                            .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: primaryInk))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 8).fill(AppColors.primary.withValues(alpha: 0.1)))
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .pressable { Task { await showCreateSheet() } }
                }
            }
            .padding((canAddSubTask || !parentIds.isEmpty)
                ? EdgeInsets(top: 4, leading: 16, bottom: all.isEmpty ? 4 : 0, trailing: 16)
                : EdgeInsets(top: 12, leading: 16, bottom: all.isEmpty ? 12 : 6, trailing: 16))

            if !all.isEmpty {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(trackColor)
                        .frame(height: 4)
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(progressValue >= 1.0 ? AppColors.success : AppColors.primary)
                            .animation(.easeOutCubic(0.4), value: progressValue >= 1.0)
                            .frame(width: proxy.size.width * progressValue, height: 4)
                    }
                    .frame(height: 4)
                }
                .padding(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))

                HStack(spacing: 6) {
                    filterPill(L10n.all, 0)
                    filterPill(L10n.subTaskFilterActive, 1)
                    filterPill(L10n.subTaskFilterCompleted, 2)
                }
                .padding(EdgeInsets(top: 0, leading: 16, bottom: 2, trailing: 16))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Colors.transparent)
    }

    private func bodyView(_ all: [SubTaskModel], isLoading: Bool) -> some View {
        let glass = AppGlass.of(colorScheme)
        let cardColor = glass.fill
        let borderColor = glass.sep
        let divColor = glass.sep
        let access = AccessRules(perm: perm, entity: entityProvider)
        let canViewSubTasks = access.canViewSubTasks
        let tree = SubTaskTree.of(all)
        let locked = provider.isTaskLocked(taskId)
        let task = provider.taskFor(taskId)
        let rootGroup = SubTaskOrder.siblings(all, nil)
        let rootsDraggable = canReorder(rootGroup, task, access, locked)
        let reserveHandle = rootsDraggable
            || all.contains { tree.hasChildren($0.id) && canReorder(tree.childrenOf($0.id), task, access, locked) }
        let roots = tree.roots
        let visibleRoots: [SubTaskModel] = filter == 0
            ? roots
            : (filter == 1 ? roots.filter { !$0.isComplete } : roots.filter(\.isComplete))
        let state = drag
        return VStack(alignment: .leading, spacing: 0) {
            if locked && canViewSubTasks {
                LockedHint(label: L10n.taskLockedHint)
                    .padding(.bottom, 10)
            }
            if isLoading {
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 20)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .padding(1)
                    .background(RoundedRectangle(cornerRadius: 12).fill(cardColor))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(borderColor, lineWidth: 1))
            } else if all.isEmpty {
                Text(canViewSubTasks ? L10n.subTaskEmpty : L10n.accessDenied)
                    .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .padding(1)
                    .background(RoundedRectangle(cornerRadius: 12).fill(cardColor))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(borderColor, lineWidth: 1))
            } else if visibleRoots.isEmpty && filter != 0 {
                Text(filter == 1 ? L10n.subTaskNoActive : L10n.subTaskNoCompleted)
                    .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2))
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .padding(1)
                    .background(RoundedRectangle(cornerRadius: 12).fill(cardColor))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(borderColor, lineWidth: 1))
            } else {
                ForEach(Array(visibleRoots.enumerated()), id: \.element.id) { i, root in
                    if filter == 0 && i <= rootGroup.count {
                        gapTarget(parentId: nil, index: i, group: rootGroup, depth: 0, divColor: divColor)
                    }
                    accordionGroup(
                        root,
                        tree,
                        all,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        divColor: divColor,
                        draggable: rootsDraggable && !tree.isRescued(root.id),
                        reserveHandle: reserveHandle
                    )
                    .padding(.bottom, 8)
                }
                if filter == 0 && visibleRoots.count <= rootGroup.count {
                    gapTarget(parentId: nil, index: rootGroup.count, group: rootGroup, depth: 0, divColor: divColor)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            SubTaskScrollFinder { scroll in state.scrollView = scroll }
                .frame(width: 0, height: 0)
        )
    }

    var body: some View {
        let all = provider.subTasksFor(taskId)
        let isLoading = provider.isLoadingSubTasksFor(taskId)
        let parentIds = allParentIds(all)
        let expanded = expandedIds
        let allExpanded = !parentIds.isEmpty && parentIds.allSatisfy { expanded.contains($0) }
        let header = AnyView(headerView(all, parentIds: parentIds, allExpanded: allExpanded))
        let content = AnyView(
            bodyView(all, isLoading: isLoading)
                .onAppear {
                    prefetchFiles(all)
                    #if DEBUG
                    if DebugLaunch.consume("AGLIFT_SUBTASK_ACTION") == "create" {
                        DebugLaunch.after(2.5) { Task { await showCreateSheet() } }
                    }
                    if DebugLaunch.consume("AGLIFT_SUBTASK_EXPAND") == "all" {
                        DebugLaunch.after(3.0) { expandAll(provider.subTasksFor(taskId)) }
                    }
                    if let sheet = DebugLaunch.consume("AGLIFT_SUBTASK_SHEET")?.split(separator: ":"), sheet.count == 2,
                       let subTaskId = Int(sheet[1]) {
                        let kind = String(sheet[0])
                        DebugLaunch.after(3.5) {
                            guard let sub = provider.subTasksFor(taskId).first(where: { $0.id == subTaskId }) else { return }
                            if kind == "edit" {
                                Task { await showEditSheet(sub) }
                                return
                            }
                            Task { await showDetailSheet(sub) }
                            if kind == "addfile" {
                                let dark = isDark
                                let id = taskId
                                DebugLaunch.after(1.5) {
                                    Task {
                                        await Presenter.showModalBottomSheet(
                                            isScrollControlled: true,
                                            backgroundColor: .clear,
                                            topRadius: 0
                                        ) {
                                            SubTaskAddFileSheet(isDark: dark, taskId: id, subTaskId: subTaskId)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if let move = DebugLaunch.consume("AGLIFT_SUBTASK_MOVE")?.split(separator: ":"), move.count == 2,
                       let subTaskId = Int(move[0]), let toIndex = Int(move[1]) {
                        let p = provider
                        let id = taskId
                        DebugLaunch.after(4.0) { Task { await p.moveSubTask(id, subTaskId, toIndex) } }
                    }
                    if let check = DebugLaunch.consume("AGLIFT_SUBTASK_CHECK")?.split(separator: ":"),
                       let subTaskId = Int(check[0]) {
                        let times = check.count > 1 ? Int(check[1]) ?? 1 : 1
                        let p = provider
                        let id = taskId
                        let access = AccessRules(perm: perm, entity: entityProvider)
                        for i in 0..<max(times, 1) {
                            DebugLaunch.after(5.0 + Double(i) * 1.8) {
                                let all = p.subTasksFor(id)
                                guard let sub = all.first(where: { $0.id == subTaskId }) else { return }
                                if p.isTaskLocked(id) || !access.canToggleSubTask(p.taskFor(id), sub) { return }
                                if SubTaskTree.of(all).hasIncompleteDescendant(sub.id) {
                                    subTaskShowChildrenHint()
                                } else {
                                    Task { await subTaskToggleFromTile(p, id, sub) }
                                }
                            }
                        }
                    }
                    #endif
                }
                .onChange(of: all.map(\.id)) { _, _ in prefetchFiles(provider.subTasksFor(taskId)) }
        )
        if let builder {
            builder(header, content)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer().frame(height: 10)
                content
            }
        }
    }
}

struct SubTaskAnimatedReveal<Content: View>: View {
    let isExpanded: Bool
    let duration: Double
    @ViewBuilder let content: () -> Content

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        content()
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            .frame(height: isExpanded ? contentHeight : 0, alignment: .top)
            .clipped()
            .allowsHitTesting(isExpanded)
            .animation(.easeInOutCubic(duration), value: isExpanded)
    }
}

private struct SubTaskDragFeedback: View {
    let state: SubTaskDragState
    let sub: SubTaskModel
    let taskId: Int
    let isDark: Bool
    let depth: Int
    let hasChildren: Bool
    let lockedByChildren: Bool
    let indent: CGFloat
    let feedbackWidth: CGFloat
    let ghostCount: Int
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        let ghostColor = Color.alphaBlend(glass.fill, glass.page)
        let ghostBorder = isDark ? Color.white.withValues(alpha: 0.1) : AppColors.grey200
        let left = state.location.x - (state.anchorX ?? 0)
        let top = state.location.y - 24
        tile
            .frame(width: feedbackWidth)
            .background(ghostColor)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: Color.black.withValues(alpha: 0.18), radius: 4, y: 2)
            .background(alignment: .bottom) {
                if ghostCount > 0 {
                    ZStack(alignment: .bottom) {
                        if ghostCount >= 2 {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(ghostColor.withValues(alpha: 0.45))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ghostBorder.withValues(alpha: 0.6), lineWidth: 1))
                                .frame(width: feedbackWidth - 16, height: 16)
                                .offset(y: CGFloat(ghostCount) * 5.0)
                        }
                        RoundedRectangle(cornerRadius: 8)
                            .fill(ghostColor.withValues(alpha: 0.65))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ghostBorder, lineWidth: 1))
                            .frame(width: feedbackWidth - 8, height: 16)
                            .offset(y: ghostCount == 1 ? 5.0 : 5.0 * CGFloat(ghostCount) - 5)
                    }
                }
            }
            .offset(x: left, y: top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
    }

    @ViewBuilder
    private var tile: some View {
        if depth == 0 {
            SubTaskTile(subTask: sub, taskId: taskId, isDark: isDark, hasChildren: hasChildren, isExpanded: false, lockedByChildren: lockedByChildren, onToggleExpand: {}, onTap: {})
        } else {
            SubTaskChildTile(subTask: sub, taskId: taskId, isDark: isDark, indentLeft: indent, hasChildren: hasChildren, isExpanded: false, lockedByChildren: lockedByChildren, onToggleExpand: {}, onTap: {})
        }
    }
}
