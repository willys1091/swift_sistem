import Foundation

struct DiscussionUserRef: Identifiable, Hashable {
    let id: Int
    let name: String

    init(id: Int, name: String) {
        self.id = id
        self.name = name
    }

    static func fromJson(_ json: JSON) -> DiscussionUserRef {
        DiscussionUserRef(
            id: numToInt(json["id"]) ?? 0,
            name: json["name"] as? String ?? ""
        )
    }

    var initials: String {
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: " ")
        if parts.count >= 2 {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        return !name.isEmpty ? String(name.prefix(1)).uppercased() : "?"
    }
}

struct DiscussionReplyModel: Identifiable, Hashable {
    let id: Int
    let user: DiscussionUserRef?
    let body: String
    let createdAt: DateTime?
    let updatedAt: DateTime?

    init(id: Int, user: DiscussionUserRef? = nil, body: String, createdAt: DateTime? = nil, updatedAt: DateTime? = nil) {
        self.id = id
        self.user = user
        self.body = body
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    static func fromJson(_ json: JSON) -> DiscussionReplyModel {
        var user: DiscussionUserRef?
        if let rawUser = json["user"] as? JSON {
            user = DiscussionUserRef.fromJson(rawUser)
        }
        return DiscussionReplyModel(
            id: numToInt(json["id"]) ?? 0,
            user: user,
            body: json["body"] as? String ?? "",
            createdAt: json["created_at"] != nil
                ? DateTime.tryParse(json["created_at"] as? String)?.toLocal()
                : nil,
            updatedAt: json["updated_at"] != nil
                ? DateTime.tryParse(json["updated_at"] as? String)?.toLocal()
                : nil
        )
    }

    func copyWith(id: Int? = nil, user: DiscussionUserRef? = nil, body: String? = nil) -> DiscussionReplyModel {
        DiscussionReplyModel(
            id: id ?? self.id,
            user: user ?? self.user,
            body: body ?? self.body,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

private func numToInt(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber, !JsonParser.isBoolNumber(number) else { return nil }
    return JsonParser.toInt(number)
}
