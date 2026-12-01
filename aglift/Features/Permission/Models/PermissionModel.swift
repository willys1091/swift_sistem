import Foundation

enum PermissionType: Int, CaseIterable {
    case added = 0
    case owned = 1
    case both = 2
    case all = 3
    case none = 4

    static func fromId(_ id: Int?) -> PermissionType {
        switch id {
        case 1: return .added
        case 2: return .owned
        case 3: return .both
        case 4: return .all
        default: return .none
        }
    }

    var backendId: Int { rawValue + 1 }

    var hasAccess: Bool { self != .none }
    var canSeeAll: Bool { self == .all }
    var canSeeOwned: Bool { self == .owned || self == .both || self == .all }
    var canSeeAdded: Bool { self == .added || self == .both || self == .all }
}

struct PermissionModel {
    let id: Int
    let name: String
    let displayName: String
    let module: String
    let type: PermissionType

    static func fromJson(_ json: JSON) -> PermissionModel {
        PermissionModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: JsonParser.toStr(json["name"]) ?? "",
            displayName: JsonParser.toStr(json["display_name"]) ?? "",
            module: JsonParser.toStr(json["module"]) ?? "",
            type: PermissionType.fromId(JsonParser.toInt(json["permission_type_id"]))
        )
    }

    func toJson() -> JSON {
        [
            "id": id,
            "name": name,
            "display_name": displayName,
            "module": module,
            "permission_type_id": type.backendId,
        ]
    }
}

struct PermissionCache {
    let permissions: [PermissionModel]
    let fetchedAt: DateTime
    let userId: Int
    let companyId: Int

    func isExpired(ttl: Duration = Duration(hours: 24)) -> Bool {
        DateTime.now().difference(fetchedAt) > ttl
    }

    func isValidFor(_ userId: Int, _ companyId: Int) -> Bool {
        self.userId == userId && self.companyId == companyId
    }
}
