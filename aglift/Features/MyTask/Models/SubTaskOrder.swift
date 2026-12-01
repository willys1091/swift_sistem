import Foundation

struct SubTaskMove {
    let subTasks: [SubTaskModel]
    let items: [[String: Any?]]
}

enum SubTaskOrder {
    static func compare(_ a: SubTaskModel, _ b: SubTaskModel) -> Int {
        if a.position != b.position { return a.position < b.position ? -1 : 1 }
        if let ca = a.createdAt, let cb = b.createdAt {
            let byCreated = ca.compareTo(cb)
            if byCreated != 0 { return byCreated }
        }
        return a.id < b.id ? -1 : (a.id > b.id ? 1 : 0)
    }

    static func sorted(_ list: [SubTaskModel]) -> [SubTaskModel] {
        list.sorted { compare($0, $1) < 0 }
    }

    static func siblings(_ all: [SubTaskModel], _ parentId: Int?) -> [SubTaskModel] {
        sorted(all.filter { $0.reffId == parentId })
    }

    static func indexForGap(_ from: Int, _ gap: Int) -> Int { gap > from ? gap - 1 : gap }

    static func move(_ all: [SubTaskModel], _ subTaskId: Int, _ toIndex: Int) -> SubTaskMove? {
        guard let moved = all.first(where: { $0.id == subTaskId }) else { return nil }

        var group = siblings(all, moved.reffId)
        guard let from = group.firstIndex(where: { $0.id == subTaskId }) else { return nil }
        let to = min(max(toIndex, 0), group.count - 1)
        if from == to { return nil }

        group.remove(at: from)
        group.insert(moved, at: to)

        var positions: [Int: Int] = [:]
        for (i, s) in group.enumerated() { positions[s.id] = i }
        let updated = sorted(all.map { s in
            if let p = positions[s.id] { return s.copyWith(position: p) }
            return s
        })

        return SubTaskMove(
            subTasks: updated,
            items: group.enumerated().map { i, s -> [String: Any?] in ["id": s.id, "position": i] }
        )
    }
}

struct SubTaskTree {
    let roots: [SubTaskModel]
    private let children: [Int: [SubTaskModel]]
    private let depth: [Int: Int]
    private let rescued: Set<Int>
    private let incompleteBelow: Set<Int>

    static func of(_ all: [SubTaskModel]) -> SubTaskTree {
        let sorted = SubTaskOrder.sorted(all)
        let ids = Set(sorted.map(\.id))
        var byParent: [Int?: [SubTaskModel]] = [:]
        for s in sorted {
            byParent[s.reffId, default: []].append(s)
        }

        var roots: [SubTaskModel] = []
        var children: [Int: [SubTaskModel]] = [:]
        var depth: [Int: Int] = [:]
        var rescued = Set<Int>()

        func walk(_ node: SubTaskModel, _ level: Int) {
            depth[node.id] = level
            var kids: [SubTaskModel] = []
            for child in byParent[node.id] ?? [] {
                if depth[child.id] != nil { continue }
                kids.append(child)
                walk(child, level + 1)
            }
            if !kids.isEmpty { children[node.id] = kids }
        }

        func addRoot(_ s: SubTaskModel, rescue: Bool = false) {
            roots.append(s)
            if rescue { rescued.insert(s.id) }
            walk(s, 0)
        }

        for s in byParent[nil] ?? [] {
            addRoot(s)
        }
        for s in sorted where depth[s.id] == nil && !(s.reffId.map { ids.contains($0) } ?? false) {
            addRoot(s, rescue: true)
        }
        for s in sorted where depth[s.id] == nil {
            addRoot(s, rescue: true)
        }

        var incompleteBelow = Set<Int>()
        func markIncompleteBelow(_ node: SubTaskModel) -> Bool {
            var below = false
            for child in children[node.id] ?? [] {
                let childBelow = markIncompleteBelow(child)
                if childBelow || child.status == "incomplete" { below = true }
            }
            if below { incompleteBelow.insert(node.id) }
            return below
        }

        for root in roots {
            _ = markIncompleteBelow(root)
        }

        return SubTaskTree(roots: roots, children: children, depth: depth, rescued: rescued, incompleteBelow: incompleteBelow)
    }

    func childrenOf(_ id: Int) -> [SubTaskModel] { children[id] ?? [] }

    func hasChildren(_ id: Int) -> Bool { children[id] != nil }

    func depthOf(_ id: Int) -> Int { depth[id] ?? 0 }

    func isRescued(_ id: Int) -> Bool { rescued.contains(id) }

    func hasIncompleteDescendant(_ id: Int) -> Bool { incompleteBelow.contains(id) }
}
