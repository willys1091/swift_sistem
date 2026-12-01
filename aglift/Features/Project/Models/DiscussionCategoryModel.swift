import SwiftUI

struct DiscussionCategoryModel: Identifiable, Hashable {
    let id: Int
    let name: String
    let color: String

    init(id: Int, name: String, color: String) {
        self.id = id
        self.name = name
        self.color = color
    }

    static func fromJson(_ json: JSON) -> DiscussionCategoryModel {
        DiscussionCategoryModel(
            id: numToInt(json["id"]) ?? 0,
            name: json["name"] as? String ?? "",
            color: json["color"] as? String ?? "#0B5FCC"
        )
    }

    var flutterColor: Color {
        var hex = color
        if let range = hex.range(of: "#") {
            hex.removeSubrange(range)
        }
        var source = "FF" + hex
        while let last = source.unicodeScalars.last, CharacterSet.whitespacesAndNewlines.contains(last) {
            source.unicodeScalars.removeLast()
        }
        guard let value = Int64(source, radix: 16) else {
            return AppColors.primary
        }
        return Color(hex: UInt32(truncatingIfNeeded: value))
    }

    private static func numToInt(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, !JsonParser.isBoolNumber(number) else { return nil }
        return JsonParser.toInt(number)
    }
}
