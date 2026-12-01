import SwiftUI

enum FinanceRequestKind: CaseIterable, Hashable {
    case advance, reimbursement, pettyCash
}

extension FinanceRequestKind {
    var path: String {
        switch self {
        case .advance: return "expenses"
        case .reimbursement: return "reimbursements"
        case .pettyCash: return "pettycashes"
        }
    }

    var resourceKey: String {
        switch self {
        case .advance: return "expense"
        case .reimbursement: return "reimbursement"
        case .pettyCash: return "pettycash"
        }
    }

    var approvalModule: String { resourceKey }

    var hasUrgency: Bool { self != .pettyCash }

    var billRequired: Bool { self != .advance }

    var billRemovable: Bool { !billRequired }

    var viewPermission: String {
        switch self {
        case .advance: return AppPermissions.viewExpenses
        case .reimbursement: return AppPermissions.viewReimbursements
        case .pettyCash: return AppPermissions.viewPettycashes
        }
    }

    var addPermission: String {
        switch self {
        case .advance: return AppPermissions.addExpenses
        case .reimbursement: return AppPermissions.addReimbursements
        case .pettyCash: return AppPermissions.addPettycashes
        }
    }

    var accent: Color {
        switch self {
        case .advance: return Color(hex: 0xFFF57C00)
        case .reimbursement: return Color(hex: 0xFFC2185B)
        case .pettyCash: return Color(hex: 0xFF2E7D32)
        }
    }

    var accentDark: Color {
        switch self {
        case .advance: return Color(hex: 0xFFE65100)
        case .reimbursement: return Color(hex: 0xFF880E4F)
        case .pettyCash: return Color(hex: 0xFF1B5E20)
        }
    }

    var icon: IconData {
        switch self {
        case .advance: return Icons.payments_rounded
        case .reimbursement: return Icons.receipt_long_rounded
        case .pettyCash: return Icons.savings_rounded
        }
    }

    var title: String {
        switch self {
        case .advance: return L10n.financeAdvance
        case .reimbursement: return L10n.financeReimbursement
        case .pettyCash: return L10n.financePettyCash
        }
    }

    static func fromModule(_ module: String) -> FinanceRequestKind? {
        for kind in FinanceRequestKind.allCases {
            if kind.approvalModule == module { return kind }
        }
        return nil
    }
}

private func financeAmount(_ raw: Any?) -> Double {
    guard let raw, !(raw is NSNull) else { return 0 }
    return Double(JsonParser.dartString(raw).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
}

private func financeMap(_ raw: Any?) -> JSON? {
    raw as? JSON
}

private func financeIsTrue(_ raw: Any?) -> Bool {
    JsonParser.isBoolNumber(raw) && (raw as? NSNumber)?.boolValue == true
}

private func financeIsOne(_ raw: Any?) -> Bool {
    guard let number = raw as? NSNumber, !JsonParser.isBoolNumber(raw) else { return false }
    return number.doubleValue == 1
}

private func financeRows(_ json: JSON, _ key: String) -> [JSON] {
    (json[key] as? [Any] ?? []).compactMap { $0 as? JSON }
}

private func financeIdLabel(_ raw: Any?) -> String {
    "#\(JsonParser.dartString(raw ?? NSNull()))"
}

struct FinanceApprovalStep: Identifiable {
    let id: Int
    let stateId: Int
    let stateName: String?
    let isFinal: Bool
    let userName: String?
    let status: String
    let remarks: String?
    let approvalDate: DateTime?

    init(id: Int, stateId: Int, stateName: String? = nil, isFinal: Bool = false, userName: String? = nil, status: String, remarks: String? = nil, approvalDate: DateTime? = nil) {
        self.id = id
        self.stateId = stateId
        self.stateName = stateName
        self.isFinal = isFinal
        self.userName = userName
        self.status = status
        self.remarks = remarks
        self.approvalDate = approvalDate
    }

    static func fromJson(_ json: JSON) -> FinanceApprovalStep {
        FinanceApprovalStep(
            id: JsonParser.toInt(json["id"]) ?? 0,
            stateId: JsonParser.toInt(json["state_id"]) ?? 0,
            stateName: JsonParser.toStr(json["state_name"]),
            isFinal: JsonParser.toBool(json["is_final"]) ?? false,
            userName: JsonParser.toStr(financeMap(json["user"])?["name"]),
            status: (JsonParser.toStr(json["status"]) ?? "").lowercased(),
            remarks: JsonParser.toStr(json["remarks"]),
            approvalDate: parseApiDate(json["approval_date"])
        )
    }

    var isApproved: Bool { status.contains("approv") }
    var isRejected: Bool { status.contains("reject") || status.contains("declin") }
    var isPending: Bool { !isApproved && !isRejected }
}

struct FinanceRequestModel: Identifiable {
    let kind: FinanceRequestKind
    let id: Int
    let code: String
    let itemName: String
    let categoryId: Int?
    let categoryName: String?
    let isDetail: Bool
    let purchaseDate: DateTime?
    let purchaseFrom: String?
    let price: Double
    let currencyId: Int?
    let currencySymbol: String?
    let currencyCode: String?
    let exchangeRate: Double?
    let clientId: Int?
    let clientName: String?
    let projectId: Int?
    let projectName: String?
    let requesterName: String?
    let urgency: String
    let paymentType: String
    let status: String
    let description: String?
    let payee: String?
    let bankName: String?
    let bankAccount: String?
    let isCopied: Bool
    let copyReff: Int?
    let createdAt: DateTime?
    let bill: String?
    let billUrl: String?
    let details: [SettlementDetailModel]
    let approvals: [FinanceApprovalStep]

    init(
        kind: FinanceRequestKind,
        id: Int,
        code: String,
        itemName: String,
        categoryId: Int? = nil,
        categoryName: String? = nil,
        isDetail: Bool = false,
        purchaseDate: DateTime? = nil,
        purchaseFrom: String? = nil,
        price: Double,
        currencyId: Int? = nil,
        currencySymbol: String? = nil,
        currencyCode: String? = nil,
        exchangeRate: Double? = nil,
        clientId: Int? = nil,
        clientName: String? = nil,
        projectId: Int? = nil,
        projectName: String? = nil,
        requesterName: String? = nil,
        urgency: String = "normal",
        paymentType: String = "cash",
        status: String,
        description: String? = nil,
        payee: String? = nil,
        bankName: String? = nil,
        bankAccount: String? = nil,
        isCopied: Bool = false,
        copyReff: Int? = nil,
        createdAt: DateTime? = nil,
        bill: String? = nil,
        billUrl: String? = nil,
        details: [SettlementDetailModel] = [],
        approvals: [FinanceApprovalStep] = []
    ) {
        self.kind = kind
        self.id = id
        self.code = code
        self.itemName = itemName
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.isDetail = isDetail
        self.purchaseDate = purchaseDate
        self.purchaseFrom = purchaseFrom
        self.price = price
        self.currencyId = currencyId
        self.currencySymbol = currencySymbol
        self.currencyCode = currencyCode
        self.exchangeRate = exchangeRate
        self.clientId = clientId
        self.clientName = clientName
        self.projectId = projectId
        self.projectName = projectName
        self.requesterName = requesterName
        self.urgency = urgency
        self.paymentType = paymentType
        self.status = status
        self.description = description
        self.payee = payee
        self.bankName = bankName
        self.bankAccount = bankAccount
        self.isCopied = isCopied
        self.copyReff = copyReff
        self.createdAt = createdAt
        self.bill = bill
        self.billUrl = billUrl
        self.details = details
        self.approvals = approvals
    }

    static func fromJson(_ kind: FinanceRequestKind, _ json: JSON) -> FinanceRequestModel {
        let category = financeMap(json["category_id"])
        let currency = financeMap(json["currency_id"])
        let client = financeMap(json["client"])
        let project = financeMap(json["project"])
        let user = financeMap(json["user"])

        return FinanceRequestModel(
            kind: kind,
            id: JsonParser.toInt(json["id"]) ?? 0,
            code: JsonParser.toStr(json["code"]) ?? financeIdLabel(json["id"]),
            itemName: JsonParser.toStr(json["item_name"]) ?? "",
            categoryId: category != nil ? JsonParser.toInt(category?["id"]) : JsonParser.toInt(json["category_id"]),
            categoryName: JsonParser.toStr(category?["category_name"]),
            isDetail: JsonParser.toInt(json["is_detail"]) == 1 || financeIsTrue(json["is_detail"]),
            purchaseDate: parseApiDate(json["purchase_date"]),
            purchaseFrom: JsonParser.toStr(json["purchase_from"]),
            price: financeAmount(json["price"]),
            currencyId: currency != nil ? JsonParser.toInt(currency?["id"]) : JsonParser.toInt(json["currency_id"]),
            currencySymbol: JsonParser.toStr(currency?["currency_symbol"]),
            currencyCode: JsonParser.toStr(currency?["currency_code"]),
            exchangeRate: JsonParser.toDouble(json["exchange_rate"]),
            clientId: client != nil ? JsonParser.toInt(client?["id"]) : JsonParser.toInt(json["client_id"]),
            clientName: financeNonEmpty(client?["company_name"]) ?? financeNonEmpty(client?["contact_name"]),
            projectId: project != nil ? JsonParser.toInt(project?["id"]) : JsonParser.toInt(json["project_id"]),
            projectName: JsonParser.toStr(project?["project_name"]),
            requesterName: JsonParser.toStr(user?["name"]),
            urgency: (JsonParser.toStr(json["urgency"]) ?? "normal").lowercased(),
            paymentType: (JsonParser.toStr(json["payment_type"]) ?? "cash").lowercased(),
            status: (JsonParser.toStr(json["status"]) ?? "draft").lowercased().trimmingCharacters(in: .whitespacesAndNewlines),
            description: JsonParser.toStr(json["description"]),
            payee: JsonParser.toStr(json["payee"]),
            bankName: JsonParser.toStr(json["bank_name"]),
            bankAccount: JsonParser.toStr(json["bank_account"]),
            isCopied: financeIsTrue(json["is_copied"]) || financeIsOne(json["is_copied"]),
            copyReff: JsonParser.toInt(json["copy_reff"]),
            createdAt: parseApiDate(json["created_at"]),
            bill: financeNonEmpty(json["bill"]),
            billUrl: financeNonEmpty(json["bill_url"]),
            details: financeRows(json, "\(kind.resourceKey)_detail").map { SettlementDetailModel.fromJson($0) },
            approvals: financeRows(json, "\(kind.resourceKey)_approval").map { FinanceApprovalStep.fromJson($0) }
        )
    }

    var isDraft: Bool { status == "draft" }
    var isRejected: Bool { status == "rejected" }
    var isInApproval: Bool { status == "active" || status == "on progress" }
    var isTransfer: Bool { paymentType == "transfer" }
    var isUrgent: Bool { urgency == "urgent" }
    var hasBillUrl: Bool { billUrl != nil }
    var billMissing: Bool { kind.billRequired && bill == nil }

    var timeline: [FinanceApprovalStep] {
        approvals.filter { !$0.isFinal && (isDraft || isInApproval || !$0.isPending) }
    }

    var displayTitle: String { itemName.isEmpty ? code : itemName }
}

struct FinanceOption: Identifiable {
    let id: Int
    let name: String
    let hint: String?

    init(id: Int, name: String, hint: String? = nil) {
        self.id = id
        self.name = name
        self.hint = hint
    }
}

struct FinanceHeaderCategory: Identifiable {
    let id: Int
    let name: String
    let isDetail: Bool
}

struct FinanceCurrency: Identifiable {
    let id: Int
    let code: String
    let symbol: String
    let name: String
}

struct FinanceFormOptions {
    let categories: [FinanceHeaderCategory]
    let currencies: [FinanceCurrency]
    let defaultCurrencyId: Int?
    let clients: [FinanceOption]
    let projects: [FinanceOption]
    let paymentTypes: [String]
    let urgencies: [String]

    init(
        categories: [FinanceHeaderCategory],
        currencies: [FinanceCurrency],
        defaultCurrencyId: Int? = nil,
        clients: [FinanceOption],
        projects: [FinanceOption],
        paymentTypes: [String],
        urgencies: [String]
    ) {
        self.categories = categories
        self.currencies = currencies
        self.defaultCurrencyId = defaultCurrencyId
        self.clients = clients
        self.projects = projects
        self.paymentTypes = paymentTypes
        self.urgencies = urgencies
    }

    static func fromJson(_ json: JSON) -> FinanceFormOptions {
        func strings(_ key: String) -> [String] {
            (json[key] as? [Any] ?? []).map { JsonParser.dartString($0) }
        }

        return FinanceFormOptions(
            categories: financeRows(json, "categories").map { c in
                FinanceHeaderCategory(
                    id: JsonParser.toInt(c["id"]) ?? 0,
                    name: JsonParser.toStr(c["category_name"]) ?? financeIdLabel(c["id"]),
                    isDetail: JsonParser.toInt(c["is_detail"]) == 1
                )
            },
            currencies: financeRows(json, "currencies").map { c in
                FinanceCurrency(
                    id: JsonParser.toInt(c["id"]) ?? 0,
                    code: JsonParser.toStr(c["currency_code"]) ?? "",
                    symbol: JsonParser.toStr(c["currency_symbol"]) ?? "",
                    name: JsonParser.toStr(c["currency_name"]) ?? ""
                )
            },
            defaultCurrencyId: JsonParser.toInt(json["default_currency_id"]),
            clients: financeRows(json, "clients").map { c in
                let company = financeNonEmpty(c["company_name"])
                let contact = financeNonEmpty(c["contact_name"])
                let email = financeNonEmpty(c["contact_email"])
                return FinanceOption(
                    id: JsonParser.toInt(c["id"]) ?? 0,
                    name: company ?? contact ?? email ?? financeIdLabel(c["id"]),
                    hint: company != nil ? contact : (contact != nil ? email : nil)
                )
            },
            projects: financeRows(json, "projects").map { p in
                FinanceOption(
                    id: JsonParser.toInt(p["id"]) ?? 0,
                    name: JsonParser.toStr(p["project_name"]) ?? financeIdLabel(p["id"]),
                    hint: JsonParser.toStr(p["project_short_code"])
                )
            },
            paymentTypes: strings("payment_types"),
            urgencies: strings("urgencies")
        )
    }

    func category(_ id: Int?) -> FinanceHeaderCategory? {
        for c in categories where c.id == id {
            return c
        }
        return nil
    }
}

private func financeNonEmpty(_ value: Any?) -> String? {
    guard let text = JsonParser.toStr(value)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
    return text
}
