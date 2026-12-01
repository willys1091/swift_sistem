import Foundation

struct MilestoneModel: Identifiable, Hashable {
    let id: Int
    let milestoneTitle: String
    let summary: String?
    let cost: Double?
    let status: String
    let invoiceCreated: Bool
    let addToBudget: Bool
    let currencyCode: String?
    let startDate: DateTime?
    let endDate: DateTime?

    init(
        id: Int,
        milestoneTitle: String,
        summary: String? = nil,
        cost: Double? = nil,
        status: String,
        invoiceCreated: Bool = false,
        addToBudget: Bool = false,
        currencyCode: String? = nil,
        startDate: DateTime? = nil,
        endDate: DateTime? = nil
    ) {
        self.id = id
        self.milestoneTitle = milestoneTitle
        self.summary = summary
        self.cost = cost
        self.status = status
        self.invoiceCreated = invoiceCreated
        self.addToBudget = addToBudget
        self.currencyCode = currencyCode
        self.startDate = startDate
        self.endDate = endDate
    }

    var isCompleted: Bool {
        let s = status.lowercased()
        return s.contains("complet") && !s.contains("incomplet")
    }

    static func fromJson(_ json: JSON) -> MilestoneModel {
        let currency = json["currency"] as? JSON ?? [:]

        return MilestoneModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            milestoneTitle: JsonParser.toStr(json["milestone_title"]) ?? "",
            summary: JsonParser.toStr(json["summary"]),
            cost: numToDouble(json["cost"]),
            status: JsonParser.toStr(json["status"]) ?? "incomplete",
            invoiceCreated: JsonParser.toBool(json["invoice_created"]) ?? false,
            addToBudget: JsonParser.toBool(json["add_to_budget"]) ?? false,
            currencyCode: JsonParser.toStr(currency["currency_code"] ?? currency["code"]),
            startDate: parseApiDate(json["start_date"]),
            endDate: parseApiDate(json["end_date"])
        )
    }
}

private func numToDouble(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber, !JsonParser.isBoolNumber(number) else { return nil }
    return number.doubleValue
}
