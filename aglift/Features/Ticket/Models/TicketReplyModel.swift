import Foundation

struct TicketReplyModel: Identifiable, Hashable {
    let id: Int
    let user: TicketRefModel?
    let message: String
    let createdAt: DateTime?
    let updatedAt: DateTime?

    init(id: Int, user: TicketRefModel? = nil, message: String, createdAt: DateTime? = nil, updatedAt: DateTime? = nil) {
        self.id = id
        self.user = user
        self.message = message
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    static func fromJson(_ json: JSON) -> TicketReplyModel {
        TicketReplyModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            user: TicketRefModel.maybe(json["user"]),
            message: JsonParser.toStr(json["message"]) ?? "",
            createdAt: parseDate(json["created_at"]),
            updatedAt: parseDate(json["updated_at"])
        )
    }

    private static func parseDate(_ raw: Any?) -> DateTime? {
        guard let raw, !(raw is NSNull) else { return nil }
        return DateTime.tryParse(JsonParser.dartString(raw))?.toLocal()
    }
}
