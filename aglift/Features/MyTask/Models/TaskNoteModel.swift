import Foundation

struct TaskNoteModel: Identifiable, Hashable {
    let id: Int
    let note: String
    let userId: Int?
    let userName: String?
    let createdAt: DateTime?
    let updatedAt: DateTime?

    init(id: Int, note: String, userId: Int? = nil, userName: String? = nil, createdAt: DateTime? = nil, updatedAt: DateTime? = nil) {
        self.id = id
        self.note = note
        self.userId = userId
        self.userName = userName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    static func fromJson(_ json: JSON) -> TaskNoteModel {
        let user = json["user"] as? JSON ?? [:]

        return TaskNoteModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            note: JsonParser.toStr(json["note"] ?? json["notes"] ?? json["body"]) ?? "",
            userId: JsonParser.toInt(json["user_id"] ?? user["id"]),
            userName: JsonParser.toStr(user["name"]),
            createdAt: json["created_at"] != nil ? DateTime.tryParse(JsonParser.toStr(json["created_at"]))?.toLocal() : nil,
            updatedAt: json["updated_at"] != nil ? DateTime.tryParse(JsonParser.toStr(json["updated_at"]))?.toLocal() : nil
        )
    }
}
