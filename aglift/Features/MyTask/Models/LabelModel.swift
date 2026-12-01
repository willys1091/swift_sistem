import Foundation

struct LabelModel: Identifiable, Hashable {
    let id: Int
    let labelName: String
    let color: String

    init(id: Int, labelName: String, color: String) {
        self.id = id
        self.labelName = labelName
        self.color = color
    }

    static func fromJson(_ json: JSON) -> LabelModel {
        let rawColor = json["color"] as? String
        return LabelModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            labelName: JsonParser.toStr(json["label_name"]) ?? "",
            color: rawColor?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? rawColor! : "#3b0ae1"
        )
    }
}
