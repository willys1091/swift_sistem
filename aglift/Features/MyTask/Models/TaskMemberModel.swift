import Foundation

struct TaskMemberModel: Identifiable, Hashable {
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

    static func fromJson(_ json: JSON) -> TaskMemberModel {
        TaskMemberModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: JsonParser.toStr(json["name"]) ?? "",
            email: JsonParser.toStr(json["email"]),
            avatar: JsonParser.toStr(json["image"] ?? json["avatar"] ?? json["profile_image"])
        )
    }
}
