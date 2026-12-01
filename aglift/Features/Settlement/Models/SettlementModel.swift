import Foundation

private func settlementAmount(_ raw: Any?) -> Double {
    guard let raw, !(raw is NSNull) else { return 0 }
    return Double(JsonParser.dartString(raw)) ?? 0
}

private func settlementText(_ raw: Any?) -> String? {
    guard let text = JsonParser.toStr(raw)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
    return text
}

private func settlementBool(_ raw: Any?) -> Bool {
    if let b = raw as? Bool { return b }
    return JsonParser.toInt(raw) == 1
}

struct SettlementModel: Identifiable {
    let id: Int
    let code: String
    let expenseId: Int?
    let userId: Int?
    let price: Double
    let status: String
    let isCopied: Bool
    let copyReff: Int?
    let createdAt: DateTime?

    static func fromJson(_ json: JSON) -> SettlementModel {
        SettlementModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            code: JsonParser.toStr(json["code"]) ?? "#\(JsonParser.dartString(json["id"]))",
            expenseId: JsonParser.toInt(json["expense_id"]),
            userId: JsonParser.toInt(json["user_id"]),
            price: settlementAmount(json["price"]),
            status: (JsonParser.toStr(json["status"]) ?? "draft").lowercased().trimmingCharacters(in: .whitespaces),
            isCopied: settlementBool(json["is_copied"]),
            copyReff: JsonParser.toInt(json["copy_reff"]),
            createdAt: parseApiDate(json["created_at"])
        )
    }

    var isDraft: Bool { status == "draft" }
    var isRejected: Bool { status == "rejected" }
    var isInApproval: Bool { status == "active" || status == "on progress" }
}

struct SettlementAdvance: Identifiable {
    let id: Int
    let code: String
    let itemName: String
    let price: Double
    let purchaseDate: DateTime?
    let description: String?
    let status: String?

    static func fromJson(_ json: JSON) -> SettlementAdvance {
        SettlementAdvance(
            id: JsonParser.toInt(json["id"]) ?? 0,
            code: JsonParser.toStr(json["code"]) ?? "#\(JsonParser.dartString(json["id"]))",
            itemName: JsonParser.toStr(json["item_name"]) ?? "",
            price: settlementAmount(json["price"]),
            purchaseDate: parseApiDate(json["purchase_date"]),
            description: JsonParser.toStr(json["description"]),
            status: JsonParser.toStr(json["status"])
        )
    }
}

struct SettlementDetailModel: Identifiable {
    let id: Int
    let categoryId: Int?
    let categoryName: String?
    let remarks: String
    let amount: Double
    let estdate: DateTime?
    let bill: String?
    let billUrl: String?

    static func fromJson(_ json: JSON) -> SettlementDetailModel {
        let category = json["category_id"]
        return SettlementDetailModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            categoryId: (category as? JSON).map { JsonParser.toInt($0["id"]) } ?? JsonParser.toInt(category),
            categoryName: (category as? JSON).flatMap { JsonParser.toStr($0["category_name"]) ?? JsonParser.toStr($0["type"]) },
            remarks: JsonParser.toStr(json["remarks"]) ?? "",
            amount: settlementAmount(json["amount"]),
            estdate: parseApiDate(json["estdate"]),
            bill: settlementText(json["bill"]),
            billUrl: settlementText(json["bill_url"])
        )
    }

    var hasBillUrl: Bool { billUrl != nil }
}

struct SettlementCategory: Identifiable {
    let id: Int
    let name: String

    static func fromJson(_ json: JSON) -> SettlementCategory {
        let id = JsonParser.toInt(json["id"]) ?? 0
        return SettlementCategory(
            id: id,
            name: JsonParser.toStr(json["category_name"]) ?? JsonParser.toStr(json["type"]) ?? "#\(id)"
        )
    }
}

struct SettlementAction: Identifiable {
    let actionId: Int
    let name: String
    let apvStatus: String

    var id: Int { actionId }

    static func fromJson(_ json: JSON) -> SettlementAction {
        SettlementAction(
            actionId: JsonParser.toInt(json["action_id"]) ?? 0,
            name: JsonParser.toStr(json["name"]) ?? "",
            apvStatus: (JsonParser.toStr(json["apv_status"]) ?? "").lowercased()
        )
    }

    var isReject: Bool { apvStatus.contains("reject") || name.lowercased().contains("reject") }
    var isApprove: Bool { apvStatus.contains("approv") || name.lowercased().contains("approv") }
}
