import Foundation

struct NotificationTarget {
    let kind: String
    let id: Int?
    let view: String?

    init(kind: String = "none", id: Int? = nil, view: String? = nil) {
        self.kind = kind
        self.id = id
        self.view = view
    }

    var opensSomething: Bool { kind != "none" && id != nil }

    static func fromJson(_ raw: Any?) -> NotificationTarget {
        guard let raw = raw as? JSON else { return NotificationTarget() }
        return NotificationTarget(
            kind: JsonParser.toStr(raw["kind"]) ?? "none",
            id: JsonParser.toInt(raw["id"]),
            view: JsonParser.toStr(raw["view"])
        )
    }
}

struct NotificationActor {
    let id: Int?
    let name: String
    let avatar: String?

    static func fromJson(_ raw: Any?) -> NotificationActor? {
        guard let raw = raw as? JSON else { return nil }
        let name = JsonParser.toStr(raw["name"]) ?? ""
        if name.isEmpty { return nil }
        let avatar = JsonParser.toStr(raw["avatar"])
        return NotificationActor(
            id: JsonParser.toInt(raw["id"]),
            name: name,
            avatar: avatar == nil || avatar!.isEmpty ? nil : avatar
        )
    }
}

struct NotificationModel: Identifiable {
    let id: String
    let type: String
    let target: NotificationTarget
    let subject: String?
    let text: String
    let actor: NotificationActor?
    let extra: JSON
    let readAt: DateTime?
    let createdAt: DateTime?

    var isRead: Bool { readAt != nil }

    func withReadAt(_ value: DateTime?) -> NotificationModel {
        NotificationModel(
            id: id,
            type: type,
            target: target,
            subject: subject,
            text: text,
            actor: actor,
            extra: extra,
            readAt: value,
            createdAt: createdAt
        )
    }

    static func fromJson(_ json: JSON) -> NotificationModel {
        let subject = JsonParser.toStr(json["subject"])?.trimmingCharacters(in: .whitespacesAndNewlines)
        return NotificationModel(
            id: JsonParser.toStr(json["id"]) ?? "",
            type: JsonParser.toStr(json["type"]) ?? "",
            target: NotificationTarget.fromJson(json["target"]),
            subject: subject == nil || subject!.isEmpty ? nil : subject,
            text: JsonParser.toStr(json["text"]) ?? "",
            actor: NotificationActor.fromJson(json["actor"]),
            extra: json["extra"] as? JSON ?? [:],
            readAt: parseApiDate(json["read_at"]),
            createdAt: parseApiDate(json["created_at"])
        )
    }

    static func fromPush(_ data: JSON) -> NotificationModel {
        func text(_ key: String) -> String? {
            let value = JsonParser.toStr(data[key])?.trimmingCharacters(in: .whitespacesAndNewlines)
            return value == nil || value!.isEmpty ? nil : value
        }

        return NotificationModel(
            id: text("notification_id") ?? "",
            type: text("type") ?? "",
            target: NotificationTarget(
                kind: text("target_kind") ?? "none",
                id: JsonParser.toInt(text("target_id")),
                view: text("target_view")
            ),
            subject: nil,
            text: text("body") ?? text("title") ?? "",
            actor: nil,
            extra: [:],
            readAt: nil,
            createdAt: nil
        )
    }
}
