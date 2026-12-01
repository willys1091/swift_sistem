import Foundation

enum TaskRequirementKind {
    case dependency, file, subTasks
}

struct TaskRequirement {
    let kind: TaskRequirementKind
    let dependencyId: Int?
    let dependencyTitle: String?
    let done: Int
    let total: Int

    static func dependency(_ id: Int, _ title: String) -> TaskRequirement {
        TaskRequirement(kind: .dependency, dependencyId: id, dependencyTitle: title, done: 0, total: 0)
    }

    static func file() -> TaskRequirement {
        TaskRequirement(kind: .file, dependencyId: nil, dependencyTitle: nil, done: 0, total: 0)
    }

    static func subTasks(_ done: Int, _ total: Int) -> TaskRequirement {
        TaskRequirement(kind: .subTasks, dependencyId: nil, dependencyTitle: nil, done: done, total: total)
    }
}

enum TaskRequirements {
    static let dependencyTitleLimit = 40

    static func of(
        _ task: TaskModel,
        dependency: TaskModel? = nil,
        files: [TaskFileModel]? = nil,
        subTasks: [SubTaskModel]? = nil
    ) -> [TaskRequirement] {
        if task.isContentLocked { return [] }
        var result: [TaskRequirement] = []

        if let dependencyId = task.dependentTaskId,
           let dependency,
           dependency.id == dependencyId,
           !dependency.isContentLocked {
            result.append(.dependency(dependency.id, limitTitle(dependency.heading)))
        }

        if let files, files.isEmpty {
            result.append(.file())
        }

        if let subTasks {
            let total = subTasks.count
            let done = subTasks.filter { $0.isComplete }.count
            if total > done { result.append(.subTasks(done, total)) }
        }

        return result
    }

    static func limitTitle(_ title: String) -> String {
        let runes = Array(title.unicodeScalars)
        if runes.count <= dependencyTitleLimit { return title }
        var head = String.UnicodeScalarView(runes.prefix(dependencyTitleLimit))
        while let last = head.last, CharacterSet.whitespacesAndNewlines.contains(last) {
            head.removeLast()
        }
        return String(head) + "..."
    }
}
