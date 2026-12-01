import Foundation

struct TaskModel: Identifiable, Hashable {
    let id: Int
    let heading: String
    let description: String?
    let taskShortCode: String?
    let priority: String
    let boardColumnId: Int?
    let boardColumnName: String?
    let boardColumnSlug: String?
    let status: String?
    let startDate: String?
    let startTime: String?
    let dueDate: String?
    let dueTime: String?
    let projectId: Int?
    let projectName: String?
    let milestoneName: String?
    let categoryId: Int?
    let categoryName: String?
    let isPrivate: Bool
    let billable: Bool
    let estimateHours: Int?
    let estimateMinutes: Int?
    let members: [TaskMemberModel]
    let labels: [LabelModel]
    let createdAt: DateTime?
    let completedAt: DateTime?
    let subTaskCount: Int
    let canEdit: Bool?
    let canDelete: Bool?
    let canChangeStatus: Bool?
    let addedById: Int?
    let createdById: Int?
    let dependentTaskId: Int?

    init(
        id: Int,
        heading: String,
        description: String? = nil,
        taskShortCode: String? = nil,
        priority: String,
        boardColumnId: Int? = nil,
        boardColumnName: String? = nil,
        boardColumnSlug: String? = nil,
        status: String? = nil,
        startDate: String? = nil,
        startTime: String? = nil,
        dueDate: String? = nil,
        dueTime: String? = nil,
        projectId: Int? = nil,
        projectName: String? = nil,
        milestoneName: String? = nil,
        categoryId: Int? = nil,
        categoryName: String? = nil,
        isPrivate: Bool = false,
        billable: Bool = false,
        estimateHours: Int? = nil,
        estimateMinutes: Int? = nil,
        members: [TaskMemberModel] = [],
        labels: [LabelModel] = [],
        createdAt: DateTime? = nil,
        completedAt: DateTime? = nil,
        subTaskCount: Int = 0,
        canEdit: Bool? = nil,
        canDelete: Bool? = nil,
        canChangeStatus: Bool? = nil,
        addedById: Int? = nil,
        createdById: Int? = nil,
        dependentTaskId: Int? = nil
    ) {
        self.id = id
        self.heading = heading
        self.description = description
        self.taskShortCode = taskShortCode
        self.priority = priority
        self.boardColumnId = boardColumnId
        self.boardColumnName = boardColumnName
        self.boardColumnSlug = boardColumnSlug
        self.status = status
        self.startDate = startDate
        self.startTime = startTime
        self.dueDate = dueDate
        self.dueTime = dueTime
        self.projectId = projectId
        self.projectName = projectName
        self.milestoneName = milestoneName
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.isPrivate = isPrivate
        self.billable = billable
        self.estimateHours = estimateHours
        self.estimateMinutes = estimateMinutes
        self.members = members
        self.labels = labels
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.subTaskCount = subTaskCount
        self.canEdit = canEdit
        self.canDelete = canDelete
        self.canChangeStatus = canChangeStatus
        self.addedById = addedById
        self.createdById = createdById
        self.dependentTaskId = dependentTaskId
    }

    var startDateTime: DateTime? { TaskModel.combine(startDate, startTime ?? "00:00") }

    var dueDateTime: DateTime? { TaskModel.combine(dueDate, dueTime ?? "23:59") }

    private static func combine(_ date: String?, _ time: String) -> DateTime? {
        guard let date else { return nil }
        let parts = time.components(separatedBy: ":")
        let h = JsonParser.toInt(!parts.isEmpty ? parts[0] : "0") ?? 0
        let m = JsonParser.toInt(parts.count > 1 ? parts[1] : "0") ?? 0
        guard var d = DateTime.tryParse(date) else { return nil }
        if d.isUtc { d = d.toLocal() }
        return DateTime(d.year, d.month, d.day, h, m)
    }

    var isCompleted: Bool {
        if completedAt != nil { return true }
        let s = (status ?? boardColumnSlug ?? "").lowercased()
        return s == "completed" || s.contains("completed")
    }

    var isContentLocked: Bool {
        (boardColumnSlug ?? status)?.lowercased() == "completed"
    }

    var isOverdue: Bool {
        guard let due = dueDateTime else { return false }
        return DateTime.now().isAfter(due) && !isCompleted
    }

    var isDueToday: Bool {
        guard let dueDate else { return false }
        let now = DateTime.now()
        guard let d = DateTime.tryParse(dueDate) else { return false }
        return d.year == now.year && d.month == now.month && d.day == now.day
    }

    var isCompletedOnTime: Bool {
        guard isCompleted, let completedAt else { return false }
        guard let due = dueDateTime else { return true }
        let start = startDateTime
        let afterStart = start == nil || !completedAt.isBefore(start!)
        return afterStart && !completedAt.isAfter(due)
    }

    var isCompletedLate: Bool {
        guard isCompleted, let completedAt else { return false }
        guard let due = dueDateTime else { return false }
        return completedAt.isAfter(due)
    }

    static func fromJson(_ json: JSON) -> TaskModel {
        let project = json["project"] as? JSON ?? [:]
        let boardColumn = json["board_column"] as? JSON ?? [:]
        let milestone = json["milestone"] as? JSON ?? [:]
        let category = json["category"] as? JSON ?? [:]

        let can = json["can"] as? JSON ?? [:]

        return TaskModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            heading: JsonParser.toStr(json["heading"]) ?? "",
            description: JsonParser.toStr(json["description"]),
            taskShortCode: JsonParser.toStr(json["task_short_code"]),
            priority: JsonParser.toStr(json["priority"]) ?? "medium",
            boardColumnId: JsonParser.toInt(json["board_column_id"]),
            boardColumnName: JsonParser.toStr(boardColumn["column_name"] ?? boardColumn["name"]),
            boardColumnSlug: JsonParser.toStr(boardColumn["slug"]),
            status: JsonParser.toStr(json["status"]),
            startDate: parseApiDay(json["start_date"]),
            startTime: normalizeTime(JsonParser.toStr(json["start_time"])),
            dueDate: parseApiDay(json["due_date"]),
            dueTime: normalizeTime(JsonParser.toStr(json["due_time"])),
            projectId: JsonParser.toInt(json["project_id"]),
            projectName: JsonParser.toStr(project["project_name"] ?? project["name"]),
            milestoneName: JsonParser.toStr(milestone["milestone_title"] ?? milestone["name"]),
            categoryId: JsonParser.toInt(category["id"] ?? json["task_category_id"]),
            categoryName: JsonParser.toStr(category["category_name"] ?? category["name"]),
            isPrivate: JsonParser.toBool(json["is_private"]) ?? false,
            billable: JsonParser.toBool(json["billable"]) ?? false,
            estimateHours: JsonParser.toInt(json["estimate_hours"]),
            estimateMinutes: JsonParser.toInt(json["estimate_minutes"]),
            members: JsonParser.toList(json["users"]) { TaskMemberModel.fromJson($0) },
            labels: JsonParser.toList(json["labels"]) { LabelModel.fromJson($0) },
            createdAt: parseApiDate(json["created_at"]),
            completedAt: parseCompletedAt(json),
            subTaskCount: JsonParser.toInt(json["sub_tasks_count"]) ?? 0,
            canEdit: JsonParser.toBool(can["edit"]),
            canDelete: JsonParser.toBool(can["delete"]),
            canChangeStatus: JsonParser.toBool(can["change_status"]),
            addedById: userId(json["added_by"]),
            createdById: userId(json["created_by"]),
            dependentTaskId: JsonParser.toInt(json["dependent_task_id"])
        )
    }

    private static func userId(_ raw: Any?) -> Int? {
        if let map = raw as? JSON { return JsonParser.toInt(map["id"]) }
        return JsonParser.toInt(raw)
    }

    private static func normalizeTime(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let parts = raw.components(separatedBy: ":")
        if parts.count < 2 { return nil }
        let h = padLeft(parts[0], 2, "0")
        let m = padLeft(parts[1], 2, "0")
        return "\(h):\(m)"
    }

    private static func padLeft(_ s: String, _ width: Int, _ padding: String) -> String {
        let delta = width - s.utf16.count
        if delta <= 0 { return s }
        return String(repeating: padding, count: delta) + s
    }

    private static let completedAtRegex = try! NSRegularExpression(
        pattern: #"^([0-9]{1,2})-([0-9]{1,2})-([0-9]{4})(?:\s+([0-9]{1,2}):([0-9]{2}))?"#
    )

    private static func parseCompletedAt(_ json: JSON) -> DateTime? {
        guard let raw = json["completed_at"] ?? json["completion_date"] ?? json["completed_on"] ?? json["complete_at"] else {
            return nil
        }
        let s = JsonParser.dartString(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        if let iso = DateTime.tryParse(s) { return iso.toLocal() }
        let range = NSRange(s.startIndex..., in: s)
        if let m = completedAtRegex.firstMatch(in: s, range: range) {
            func group(_ i: Int) -> String? {
                let r = m.range(at: i)
                guard r.location != NSNotFound, let rr = Range(r, in: s) else { return nil }
                return String(s[rr])
            }
            return DateTime(
                Int(group(3)!)!,
                Int(group(2)!)!,
                Int(group(1)!)!,
                JsonParser.toInt(group(4) ?? "0") ?? 0,
                JsonParser.toInt(group(5) ?? "0") ?? 0
            )
        }
        return nil
    }
}

struct BoardColumnModel: Identifiable, Hashable {
    let id: Int
    let name: String
    let slug: String

    init(id: Int, name: String, slug: String) {
        self.id = id
        self.name = name
        self.slug = slug
    }

    static func fromJson(_ json: JSON) -> BoardColumnModel {
        BoardColumnModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: JsonParser.toStr(json["column_name"] ?? json["name"]) ?? "",
            slug: JsonParser.toStr(json["slug"]) ?? ""
        )
    }
}
