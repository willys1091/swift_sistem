import Foundation

enum ApprovalStatus: String, CaseIterable {
    case pending
    case approved
    case rejected
}

struct ApprovalTypeError: Error, CustomStringConvertible {
    let value: Any?
    let type: String

    var description: String {
        "type '\(ApprovalTypeError.dartTypeName(value))' is not a subtype of type '\(type)' in type cast"
    }

    static func dartTypeName(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "Null" }
        if value is String { return "String" }
        if JsonParser.isBoolNumber(value) { return "bool" }
        if let number = value as? NSNumber { return JsonParser.isFloatingNumber(number) ? "double" : "int" }
        if value is JSON { return "_Map<String, dynamic>" }
        if value is [Any] { return "List<dynamic>" }
        return "\(Swift.type(of: value))"
    }
}

struct ApprovalModel: Identifiable {
    let id: Int
    let documentId: Int?
    let title: String
    let description: String?
    let module: String
    let moduleLabel: String
    let requestedByName: String
    let requestedByAvatar: String?
    let requestedAt: String
    let status: ApprovalStatus
    let extraData: JSON?

    init(
        id: Int,
        documentId: Int? = nil,
        title: String,
        description: String? = nil,
        module: String,
        moduleLabel: String,
        requestedByName: String,
        requestedByAvatar: String? = nil,
        requestedAt: String,
        status: ApprovalStatus,
        extraData: JSON? = nil
    ) {
        self.id = id
        self.documentId = documentId
        self.title = title
        self.description = description
        self.module = module
        self.moduleLabel = moduleLabel
        self.requestedByName = requestedByName
        self.requestedByAvatar = requestedByAvatar
        self.requestedAt = requestedAt
        self.status = status
        self.extraData = extraData
    }

    var isPending: Bool { status == .pending }

    static func fromJson(_ json: JSON) throws -> ApprovalModel {
        let statusStr = (JsonParser.toStr(json["status"]) ?? "").lowercased()
        let status: ApprovalStatus
        if statusStr.contains("approv") {
            status = .approved
        } else if statusStr.contains("reject") || statusStr.contains("tolak") {
            status = .rejected
        } else {
            status = .pending
        }

        let module = JsonParser.toStr(json["module"]) ?? ""
        let moduleLabel: String = JsonParser.toStr(json["module_label"]) ?? module

        let requester: Any = json["requested_by"] ?? json["requester"] ?? JSON()
        let requesterName: String
        if let requester = requester as? JSON {
            requesterName = JsonParser.toStr(
                requester["name"] ?? requester["full_name"] ?? requester["username"]
            ) ?? ""
        } else {
            requesterName = JsonParser.toStr(json["requested_by_name"]) ?? ""
        }

        let avatar: String?
        if let requester = requester as? JSON {
            avatar = try castString(json["avatar"]) ??
                castString(requester["avatar"]) ??
                castString(requester["image"])
        } else {
            avatar = nil
        }

        return ApprovalModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            documentId: JsonParser.toInt(json["document_id"]),
            title: JsonParser.toStr(json["title"] ?? json["heading"] ?? json["name"]) ?? "",
            description: try castString(json["description"]),
            module: module,
            moduleLabel: moduleLabel,
            requestedByName: requesterName,
            requestedByAvatar: avatar,
            requestedAt: JsonParser.toStr(json["requested_at"] ?? json["created_at"]) ?? "",
            status: status,
            extraData: try castMap(json["data"])
        )
    }

    private static func castString(_ value: Any?) throws -> String? {
        guard let value, !(value is NSNull) else { return nil }
        if let string = value as? String { return string }
        throw ApprovalTypeError(value: value, type: "String?")
    }

    private static func castMap(_ value: Any?) throws -> JSON? {
        guard let value, !(value is NSNull) else { return nil }
        if let map = value as? JSON { return map }
        throw ApprovalTypeError(value: value, type: "Map<String, dynamic>?")
    }
}
