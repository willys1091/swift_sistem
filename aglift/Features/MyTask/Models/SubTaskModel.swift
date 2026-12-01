import Foundation

struct SubTaskModel: Identifiable, Hashable {
    let id: Int
    let title: String
    let description: String?
    let status: String
    let reffId: Int?
    let nodes: Int
    let position: Int
    let startDate: String?
    let dueDate: String?
    let completedOn: DateTime?
    let members: [SubTaskUser]
    let addedBy: SubTaskUser?
    let createdAt: DateTime?

    init(
        id: Int,
        title: String,
        description: String? = nil,
        status: String,
        reffId: Int? = nil,
        nodes: Int = 0,
        position: Int = 0,
        startDate: String? = nil,
        dueDate: String? = nil,
        completedOn: DateTime? = nil,
        members: [SubTaskUser] = [],
        addedBy: SubTaskUser? = nil,
        createdAt: DateTime? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.status = status
        self.reffId = reffId
        self.nodes = nodes
        self.position = position
        self.startDate = startDate
        self.dueDate = dueDate
        self.completedOn = completedOn
        self.members = members
        self.addedBy = addedBy
        self.createdAt = createdAt
    }

    var isComplete: Bool { status == "complete" }
    var isTopLevel: Bool { nodes == 0 }

    func childrenFrom(_ all: [SubTaskModel]) -> [SubTaskModel] {
        all.filter { $0.reffId == id }
    }

    var dueDateTime: DateTime? {
        guard let dueDate else { return nil }
        return DateTime.tryParse(dueDate)
    }

    var isOverdue: Bool { isOverdueAt(DateTime.now()) }

    func isOverdueAt(_ now: DateTime) -> Bool {
        guard let d = dueDateTime, !isComplete else { return false }
        return DateTime(d.year, d.month, d.day)
            .isBefore(DateTime(now.year, now.month, now.day))
    }

    func copyWith(
        status: String? = nil,
        reffId: Int?? = nil,
        nodes: Int? = nil,
        position: Int? = nil,
        completedOn: DateTime?? = nil
    ) -> SubTaskModel {
        SubTaskModel(
            id: id,
            title: title,
            description: description,
            status: status ?? self.status,
            reffId: reffId == nil ? self.reffId : reffId!,
            nodes: nodes ?? self.nodes,
            position: position ?? self.position,
            startDate: startDate,
            dueDate: dueDate,
            completedOn: completedOn == nil ? self.completedOn : completedOn!,
            members: members,
            addedBy: addedBy,
            createdAt: createdAt
        )
    }

    static func fromJson(_ json: JSON) -> SubTaskModel {
        func parseMembers(_ raw: Any?) -> [SubTaskUser] {
            guard let raw = raw as? [Any] else { return [] }
            return raw.map { e -> SubTaskUser in
                if let m = e as? JSON {
                    return SubTaskUser(
                        id: JsonParser.toInt(m["id"]) ?? 0,
                        name: JsonParser.toStr(m["name"]) ?? "",
                        email: JsonParser.toStr(m["email"])
                    )
                }
                return SubTaskUser(id: JsonParser.toInt(e) ?? 0, name: "")
            }
        }

        func parseUser(_ raw: Any?) -> SubTaskUser? {
            guard let m = raw as? JSON else { return nil }
            return SubTaskUser(
                id: JsonParser.toInt(m["id"]) ?? 0,
                name: JsonParser.toStr(m["name"]) ?? "",
                email: JsonParser.toStr(m["email"])
            )
        }

        return SubTaskModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            title: JsonParser.toStr(json["title"]) ?? "",
            description: JsonParser.toStr(json["description"]),
            status: JsonParser.toStr(json["status"]) ?? "incomplete",
            reffId: JsonParser.toInt(json["reff_id"]),
            nodes: JsonParser.toInt(json["nodes"]) ?? 0,
            position: JsonParser.toInt(json["position"]) ?? 0,
            startDate: parseApiDay(json["start_date"]),
            dueDate: parseApiDay(json["due_date"]),
            completedOn: parseApiDate(json["completed_on"]),
            members: parseMembers(json["assigned_to"]),
            addedBy: parseUser(json["added_by"]),
            createdAt: parseApiDate(json["created_at"])
        )
    }
}

struct SubTaskUser: Identifiable, Hashable {
    let id: Int
    let name: String
    let email: String?

    init(id: Int, name: String, email: String? = nil) {
        self.id = id
        self.name = name
        self.email = email
    }
}
