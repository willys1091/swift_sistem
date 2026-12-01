import Foundation

func projectDeadlineDayDiff(_ deadline: DateTime, now: DateTime = .now()) -> Int {
    let d = deadline.toLocal()
    let n = now.toLocal()
    return DateTime.utc(d.year, d.month, d.day)
        .difference(DateTime.utc(n.year, n.month, n.day))
        .inDays
}

struct ProjectModel: Identifiable, Hashable {
    let id: Int
    let projectName: String
    let projectShortCode: String?
    let projectSummary: String?
    let status: String
    let startDate: DateTime?
    let startTime: String?
    let deadline: DateTime?
    let completedOn: DateTime?
    let notes: String?
    let completionPercent: Int?
    let projectBudget: Double?
    let hoursAllocated: Double?
    let categoryName: String?
    let currencyCode: String?
    let currencySymbol: String?
    let projectAdminId: Int?
    let projectAdminName: String?
    let members: [ProjectMemberModel]
    let createdAt: DateTime?

    init(
        id: Int,
        projectName: String,
        projectShortCode: String? = nil,
        projectSummary: String? = nil,
        status: String,
        startDate: DateTime? = nil,
        startTime: String? = nil,
        deadline: DateTime? = nil,
        completedOn: DateTime? = nil,
        notes: String? = nil,
        completionPercent: Int? = nil,
        projectBudget: Double? = nil,
        hoursAllocated: Double? = nil,
        categoryName: String? = nil,
        currencyCode: String? = nil,
        currencySymbol: String? = nil,
        projectAdminId: Int? = nil,
        projectAdminName: String? = nil,
        members: [ProjectMemberModel] = [],
        createdAt: DateTime? = nil
    ) {
        self.id = id
        self.projectName = projectName
        self.projectShortCode = projectShortCode
        self.projectSummary = projectSummary
        self.status = status
        self.startDate = startDate
        self.startTime = startTime
        self.deadline = deadline
        self.completedOn = completedOn
        self.notes = notes
        self.completionPercent = completionPercent
        self.projectBudget = projectBudget
        self.hoursAllocated = hoursAllocated
        self.categoryName = categoryName
        self.currencyCode = currencyCode
        self.currencySymbol = currencySymbol
        self.projectAdminId = projectAdminId
        self.projectAdminName = projectAdminName
        self.members = members
        self.createdAt = createdAt
    }

    var isCompleted: Bool {
        status.lowercased().contains("complet") ||
            status.lowercased().contains("finish") ||
            completedOn != nil
    }

    var isOverdue: Bool {
        guard !isCompleted, let deadline else { return false }
        return projectDeadlineDayDiff(deadline) < 0
    }

    static func fromJson(_ json: JSON) -> ProjectModel {
        let category = json["category"] as? JSON ?? [:]
        let currency = json["currency"] as? JSON ?? [:]
        let admin = json["project_admin"] as? JSON ?? [:]

        var memberList: [ProjectMemberModel] = []
        if let rawMembers = json["member"] as? [Any] {
            for m in rawMembers {
                if let map = m as? JSON {
                    memberList.append(ProjectMemberModel.fromJson(map))
                }
            }
        }

        return ProjectModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            projectName: JsonParser.toStr(json["project_name"]) ?? "",
            projectShortCode: JsonParser.toStr(json["project_short_code"]),
            projectSummary: JsonParser.toStr(json["project_summary"]),
            status: JsonParser.toStr(json["status"]) ?? "not started",
            startDate: parseApiDate(json["start_date"]),
            startTime: JsonParser.toStr(json["start_time"]),
            deadline: parseApiDate(json["deadline"]),
            completedOn: parseApiDate(json["completed_on"]),
            notes: JsonParser.toStr(json["notes"]),
            completionPercent: JsonParser.toInt(json["completion_percent"]),
            projectBudget: numToDouble(json["project_budget"]),
            hoursAllocated: numToDouble(json["hours_allocated"]),
            categoryName: JsonParser.toStr(category["category_name"] ?? category["name"]),
            currencyCode: JsonParser.toStr(currency["currency_code"] ?? currency["code"]),
            currencySymbol: JsonParser.toStr(currency["currency_symbol"] ?? currency["symbol"]),
            projectAdminId: JsonParser.toInt(admin["id"]),
            projectAdminName: JsonParser.toStr(admin["name"]),
            members: memberList,
            createdAt: parseApiDate(json["created_at"])
        )
    }
}

struct ProjectMemberModel: Identifiable, Hashable {
    let id: Int
    let userId: Int?
    let name: String
    let email: String?
    let avatar: String?
    let hourlyRate: Int?

    init(id: Int, userId: Int? = nil, name: String, email: String? = nil, avatar: String? = nil, hourlyRate: Int? = nil) {
        self.id = id
        self.userId = userId
        self.name = name
        self.email = email
        self.avatar = avatar
        self.hourlyRate = hourlyRate
    }

    static func fromJson(_ json: JSON) -> ProjectMemberModel {
        let user = json["user"] as? JSON ?? json

        return ProjectMemberModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            userId: JsonParser.toInt(user["id"]),
            name: JsonParser.toStr(user["name"]) ?? "",
            email: JsonParser.toStr(user["email"]),
            avatar: JsonParser.toStr(user["image"] ?? user["avatar"]),
            hourlyRate: JsonParser.toInt(json["hourly_rate"])
        )
    }
}

private func numToDouble(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber, !JsonParser.isBoolNumber(number) else { return nil }
    return number.doubleValue
}
