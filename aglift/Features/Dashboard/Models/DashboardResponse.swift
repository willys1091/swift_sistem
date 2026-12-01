import Foundation

struct DashboardResponse: Equatable {
    let success: Bool?
    let message: String?
    let data: DashboardData?

    init(success: Bool? = nil, message: String? = nil, data: DashboardData? = nil) {
        self.success = success
        self.message = message
        self.data = data
    }

    static func fromJson(_ json: JSON, dataKeys: [String]? = nil) -> DashboardResponse {
        DashboardResponse(
            success: JsonParser.toBool(json["success"]),
            message: JsonParser.toStr(json["message"]),
            data: (json["data"] as? JSON).map { DashboardData.fromJson($0, keys: dataKeys) }
        )
    }
}

struct DashboardData: Equatable {
    let greeting: String?
    let totalNotifications: Int?
    let tasks: DashboardTaskSummary?
    let tasksUnavailable: Bool

    init(
        greeting: String? = nil,
        totalNotifications: Int? = nil,
        tasks: DashboardTaskSummary? = nil,
        tasksUnavailable: Bool = false
    ) {
        self.greeting = greeting
        self.totalNotifications = totalNotifications
        self.tasks = tasks
        self.tasksUnavailable = tasksUnavailable
    }

    static func fromJson(_ json: JSON, keys: [String]? = nil) -> DashboardData {
        let rawTasks = json["tasks"]
        return DashboardData(
            greeting: JsonParser.toStr(json["greeting"]),
            totalNotifications: JsonParser.toInt(json["total_notifications"]),
            tasks: (rawTasks as? JSON).flatMap { $0["today"] is JSON ? DashboardTaskSummary.fromJson($0) : nil },
            tasksUnavailable: (keys?.contains("tasks") ?? false) && rawTasks == nil
        )
    }
}

struct DashboardTaskSummary: Equatable {
    let todayOpen: Int
    let todayCompleted: Int
    let overdue: Int
    let upcomingOpen: Int
    let todayItems: [TaskModel]
    let upcomingItems: [TaskModel]

    static func fromJson(_ json: JSON) -> DashboardTaskSummary {
        let today = json["today"] as? JSON ?? [:]
        let overdue = json["overdue"] as? JSON ?? [:]
        let upcoming = json["upcoming"] as? JSON ?? [:]

        func items(_ section: JSON) -> [TaskModel] {
            (section["items"] as? [Any] ?? []).compactMap { $0 as? JSON }.map { TaskModel.fromJson($0) }
        }

        return DashboardTaskSummary(
            todayOpen: JsonParser.toInt(today["open"]) ?? 0,
            todayCompleted: JsonParser.toInt(today["completed"]) ?? 0,
            overdue: JsonParser.toInt(overdue["open"]) ?? 0,
            upcomingOpen: JsonParser.toInt(upcoming["open"]) ?? 0,
            todayItems: items(today),
            upcomingItems: items(upcoming)
        )
    }
}
