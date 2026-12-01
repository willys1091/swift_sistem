import Foundation

struct TicketGroupOption: Identifiable, Hashable {
    let id: Int
    let name: String
    let agents: [TicketRefModel]

    init(id: Int, name: String, agents: [TicketRefModel] = []) {
        self.id = id
        self.name = name
        self.agents = agents
    }

    static func fromJson(_ json: JSON) -> TicketGroupOption {
        let rawAgents = json["agents"]
        var agents: [TicketRefModel] = []
        if let list = rawAgents as? [Any] {
            for a in list {
                if let map = a as? JSON {
                    agents.append(TicketRefModel.fromJson(map))
                }
            }
        }
        return TicketGroupOption(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: JsonParser.toStr(json["group_name"] ?? json["name"]) ?? "",
            agents: agents
        )
    }
}

struct TicketFormOptions: Hashable {
    let priorities: [String]
    let groups: [TicketGroupOption]
    let types: [TicketRefModel]
    let channels: [TicketRefModel]

    init(
        priorities: [String] = ["low", "medium", "high", "urgent"],
        groups: [TicketGroupOption] = [],
        types: [TicketRefModel] = [],
        channels: [TicketRefModel] = []
    ) {
        self.priorities = priorities
        self.groups = groups
        self.types = types
        self.channels = channels
    }

    static func fromJson(_ json: JSON) -> TicketFormOptions {
        let priorities = (json["priorities"] as? [Any]).map { list in
            list.map { $0 is NSNull ? "null" : JsonParser.dartString($0) }
        } ?? ["low", "medium", "high", "urgent"]

        func refList(_ raw: Any?) -> [TicketRefModel] {
            guard let list = raw as? [Any] else { return [] }
            return list
                .compactMap { $0 as? JSON }
                .map { TicketRefModel.fromJson($0) }
        }

        var groups: [TicketGroupOption] = []
        if let list = json["groups"] as? [Any] {
            for g in list {
                if let map = g as? JSON {
                    groups.append(TicketGroupOption.fromJson(map))
                }
            }
        }

        return TicketFormOptions(
            priorities: priorities,
            groups: groups,
            types: refList(json["types"]),
            channels: refList(json["channels"])
        )
    }
}
