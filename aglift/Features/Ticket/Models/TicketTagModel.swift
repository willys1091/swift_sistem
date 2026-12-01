import Foundation

struct TicketTagModel: Identifiable, Hashable {
    let id: Int
    let tagId: Int
    let tagName: String

    static func fromJson(_ json: JSON) -> TicketTagModel {
        let tag = json["tag"] as? JSON ?? [:]
        return TicketTagModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            tagId: JsonParser.toInt(tag["id"]) ?? 0,
            tagName: JsonParser.toStr(tag["tag_name"] ?? tag["name"]) ?? ""
        )
    }
}
