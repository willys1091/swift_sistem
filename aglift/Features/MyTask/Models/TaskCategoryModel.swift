import Foundation

struct TaskCategoryModel: Identifiable, Hashable {
    let id: Int
    let name: String

    init(id: Int, name: String) {
        self.id = id
        self.name = name
    }

    static func fromJson(_ json: JSON) -> TaskCategoryModel {
        TaskCategoryModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: JsonParser.toStr(json["category_name"] ?? json["name"]) ?? ""
        )
    }
}
