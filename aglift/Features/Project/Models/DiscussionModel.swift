import Foundation

struct DiscussionCategoryRef: Identifiable, Hashable {
    let id: Int
    let name: String

    init(id: Int, name: String) {
        self.id = id
        self.name = name
    }

    static func fromJson(_ json: JSON) -> DiscussionCategoryRef {
        DiscussionCategoryRef(
            id: numToInt(json["id"]) ?? 0,
            name: json["name"] as? String ?? ""
        )
    }
}

struct DiscussionModel: Identifiable, Hashable {
    let id: Int
    let category: DiscussionCategoryRef?
    let title: String
    let createdAt: DateTime?
    let updatedAt: DateTime?

    init(id: Int, category: DiscussionCategoryRef? = nil, title: String, createdAt: DateTime? = nil, updatedAt: DateTime? = nil) {
        self.id = id
        self.category = category
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    static func fromJson(_ json: JSON) -> DiscussionModel {
        var cat: DiscussionCategoryRef?
        if let category = json["category"] as? JSON {
            cat = DiscussionCategoryRef.fromJson(category)
        }
        return DiscussionModel(
            id: numToInt(json["id"]) ?? 0,
            category: cat,
            title: json["title"] as? String ?? "",
            createdAt: json["created_at"] != nil
                ? DateTime.tryParse(json["created_at"] as? String)?.toLocal()
                : nil,
            updatedAt: json["updated_at"] != nil
                ? DateTime.tryParse(json["updated_at"] as? String)?.toLocal()
                : nil
        )
    }

    func copyWith(
        id: Int? = nil,
        category: DiscussionCategoryRef? = nil,
        title: String? = nil,
        clearCategory: Bool = false
    ) -> DiscussionModel {
        DiscussionModel(
            id: id ?? self.id,
            category: clearCategory ? nil : (category ?? self.category),
            title: title ?? self.title,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

private func numToInt(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber, !JsonParser.isBoolNumber(number) else { return nil }
    return JsonParser.toInt(number)
}
