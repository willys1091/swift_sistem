import Foundation

struct TicketRefModel: Identifiable, Hashable {
    let id: Int
    let name: String
    let email: String?
    let avatar: String?

    init(id: Int, name: String, email: String? = nil, avatar: String? = nil) {
        self.id = id
        self.name = name
        self.email = email
        self.avatar = avatar
    }

    static func fromJson(_ json: JSON) -> TicketRefModel {
        TicketRefModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: JsonParser.toStr(
                json["name"] ??
                    json["group_name"] ??
                    json["type"] ??
                    json["channel_name"] ??
                    json["tag_name"]
            ) ?? "",
            email: JsonParser.toStr(json["email"]),
            avatar: JsonParser.toStr(json["image"] ?? json["avatar"] ?? json["profile_image"])
        )
    }

    static func maybe(_ raw: Any?) -> TicketRefModel? {
        if let map = raw as? JSON { return TicketRefModel.fromJson(map) }
        return nil
    }
}

struct TicketModel: Identifiable, Hashable {
    let id: Int
    let ticketNumber: String
    let subject: String
    let status: String
    let priority: String
    let groupId: Int?
    let agentId: Int?
    let typeId: Int?
    let channelId: Int?
    let projectId: Int?
    let taskId: Int?
    let mobile: String?
    let addedById: Int?
    let user: TicketRefModel?
    let agent: TicketRefModel?
    let group: TicketRefModel?
    let type: TicketRefModel?
    let channel: TicketRefModel?
    let tags: [TicketTagModel]
    let closeDate: DateTime?
    let createdAt: DateTime?
    let updatedAt: DateTime?

    init(
        id: Int,
        ticketNumber: String,
        subject: String,
        status: String,
        priority: String,
        groupId: Int? = nil,
        agentId: Int? = nil,
        typeId: Int? = nil,
        channelId: Int? = nil,
        projectId: Int? = nil,
        taskId: Int? = nil,
        mobile: String? = nil,
        addedById: Int? = nil,
        user: TicketRefModel? = nil,
        agent: TicketRefModel? = nil,
        group: TicketRefModel? = nil,
        type: TicketRefModel? = nil,
        channel: TicketRefModel? = nil,
        tags: [TicketTagModel] = [],
        closeDate: DateTime? = nil,
        createdAt: DateTime? = nil,
        updatedAt: DateTime? = nil
    ) {
        self.id = id
        self.ticketNumber = ticketNumber
        self.subject = subject
        self.status = status
        self.priority = priority
        self.groupId = groupId
        self.agentId = agentId
        self.typeId = typeId
        self.channelId = channelId
        self.projectId = projectId
        self.taskId = taskId
        self.mobile = mobile
        self.addedById = addedById
        self.user = user
        self.agent = agent
        self.group = group
        self.type = type
        self.channel = channel
        self.tags = tags
        self.closeDate = closeDate
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var isClosed: Bool {
        let s = status.lowercased()
        return s == "closed" || s == "resolved"
    }

    var isOpen: Bool { status.lowercased() == "open" }

    static func fromJson(_ json: JSON) -> TicketModel {
        TicketModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            ticketNumber: JsonParser.toStr(json["ticket_number"]) ?? "",
            subject: JsonParser.toStr(json["subject"]) ?? "",
            status: JsonParser.toStr(json["status"]) ?? "open",
            priority: JsonParser.toStr(json["priority"]) ?? "medium",
            groupId: JsonParser.toInt(json["group_id"]),
            agentId: JsonParser.toInt(json["agent_id"]),
            typeId: JsonParser.toInt(json["type_id"]),
            channelId: JsonParser.toInt(json["channel_id"]),
            projectId: JsonParser.toInt(json["project_id"]),
            taskId: JsonParser.toInt(json["task_id"]),
            mobile: JsonParser.toStr(json["mobile"]),
            addedById: JsonParser.toInt(json["added_by"]),
            user: TicketRefModel.maybe(json["user"]),
            agent: TicketRefModel.maybe(json["agent"]),
            group: TicketRefModel.maybe(json["group"]),
            type: TicketRefModel.maybe(json["type"]),
            channel: TicketRefModel.maybe(json["channel"]),
            tags: (json["tags"] as? [Any]).map { list in
                list.compactMap { $0 as? JSON }.map { TicketTagModel.fromJson($0) }
            } ?? [],
            closeDate: parseDate(json["close_date"]),
            createdAt: parseDate(json["created_at"]),
            updatedAt: parseDate(json["updated_at"])
        )
    }

    private static func parseDate(_ raw: Any?) -> DateTime? {
        guard let raw, !(raw is NSNull) else { return nil }
        return DateTime.tryParse(JsonParser.dartString(raw))?.toLocal()
    }
}
