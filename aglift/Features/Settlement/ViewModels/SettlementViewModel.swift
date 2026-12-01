import Foundation
import Observation

@Observable
final class SettlementViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var items: [SettlementModel] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var error: String?
    private var currentPage = 1
    private var lastPage = 1
    private(set) var total = 0
    private(set) var status: String?
    private(set) var search = ""

    private(set) var current: SettlementModel?
    private(set) var advance: SettlementAdvance?
    private(set) var details: [SettlementDetailModel] = []
    private(set) var actions: [SettlementAction] = []
    private(set) var isLoadingDetail = false
    private(set) var detailError: String?
    private(set) var isBusy = false

    private(set) var categories: [SettlementCategory] = []
    private(set) var categoriesFor: Int?

    var hasMore: Bool { currentPage < lastPage }
    var detailsTotal: Double { details.reduce(0) { $0 + $1.amount } }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func categoryName(_ id: Int?) -> String? {
        categories.first { $0.id == id }?.name
    }

    private func message(_ error: Error, _ fallback: String) -> String {
        if let e = error as? ApiException {
            if e.statusCode == 422, let msg = (e.responseData as? JSON)?["message"] as? String {
                return msg
            }
            return e.message ?? fallback
        }
        return fallback
    }

    private func list(_ response: ApiResponse) -> [JSON] {
        let raw = response.json["data"] ?? response.data
        return (raw as? [Any] ?? []).compactMap { $0 as? JSON }
    }

    private func object(_ response: ApiResponse) -> JSON? {
        response.json["data"] as? JSON
    }

    func fetchSettlements(refresh: Bool = true) async {
        if refresh {
            isLoading = true
            error = nil
        } else {
            if !hasMore || isLoadingMore || isLoading { return }
            isLoadingMore = true
        }

        do {
            var params: QueryParams = [
                "page": refresh ? 1 : currentPage + 1,
                "per_page": 15,
                "scope": "mine",
            ]
            if let status { params["status"] = status }
            if !search.isEmpty { params["search"] = search }
            let response = try await api.get("/settlements", queryParameters: params)
            let fetched = list(response).map { SettlementModel.fromJson($0) }
            let meta = JsonParser.pageMeta(response.json)
            if refresh {
                items.removeAll()
                currentPage = 1
            } else {
                currentPage += 1
            }
            items.append(contentsOf: fetched)
            lastPage = JsonParser.toInt(meta["last_page"]) ?? currentPage
            total = JsonParser.toInt(meta["total"]) ?? items.count
        } catch {
            if refresh { self.error = message(error, L10n.settlementLoadFailed) }
            debugLog("fetchSettlements error: \(error)")
        }
        isLoading = false
        isLoadingMore = false
    }

    func setStatus(_ value: String?) {
        if status == value { return }
        status = value
        Task { await fetchSettlements() }
    }

    func setSearch(_ query: String) {
        if search == query { return }
        search = query
        Task { await fetchSettlements() }
    }

    func fetchDetail(_ id: Int, silent: Bool = false) async {
        if !silent {
            isLoadingDetail = true
            detailError = nil
            if current?.id != id {
                current = nil
                advance = nil
                details = []
                actions = []
            }
        }

        do {
            async let headerRequest = api.get("/settlements/\(id)")
            async let detailsRequest = api.get("/settlements/\(id)/details", queryParameters: ["per_page": 100])
            let (headerResponse, detailsResponse) = try await (headerRequest, detailsRequest)
            guard let header = object(headerResponse) else { throw ApiException(type: .unknown, statusCode: nil, responseData: nil, message: nil) }
            let settlement = SettlementModel.fromJson(header)
            current = settlement
            details = list(detailsResponse).map { SettlementDetailModel.fromJson($0) }
            replaceInList(settlement)
            let needsCategories = categories.isEmpty || categoriesFor != settlement.id
            async let advanceTask: Void = loadAdvance(settlement)
            async let actionsTask: Void = loadActions(settlement)
            async let categoriesTask: String? = needsCategories ? fetchCategories(settlementId: settlement.id) : nil
            _ = await (advanceTask, actionsTask, categoriesTask)
        } catch {
            if !silent || current == nil { detailError = message(error, L10n.settlementDetailLoadFailed) }
            debugLog("fetchSettlementDetail error: \(error)")
        }
        isLoadingDetail = false
    }

    private func loadAdvance(_ settlement: SettlementModel) async {
        guard let expenseId = settlement.expenseId, advance?.id != expenseId else { return }
        do {
            let response = try await api.get("/expenses/\(expenseId)")
            if let data = object(response) { advance = SettlementAdvance.fromJson(data) }
        } catch {
            debugLog("fetchSettlementAdvance error: \(error)")
        }
    }

    private func loadActions(_ settlement: SettlementModel) async {
        actions = []
        guard settlement.isInApproval else { return }
        do {
            let response = try await api.get("/settlements/\(settlement.id)/available-action")
            actions = list(response).map { SettlementAction.fromJson($0) }.filter { $0.actionId != 0 }
        } catch {
            debugLog("fetchSettlementActions error: \(error)")
        }
    }

    private func replaceInList(_ settlement: SettlementModel) {
        if let index = items.firstIndex(where: { $0.id == settlement.id }) {
            items[index] = settlement
        }
    }

    @discardableResult
    func fetchCategories(settlementId: Int? = nil) async -> String? {
        do {
            let response: ApiResponse
            do {
                var params: QueryParams = [:]
                if let settlementId { params["settlement_id"] = settlementId }
                response = try await api.get("/settlements/category-details", queryParameters: params)
            } catch let e as ApiException {
                if e.statusCode != 404 { throw e }
                response = try await api.get("/expenses/category-details")
            }
            categories = list(response).map { SettlementCategory.fromJson($0) }
            categoriesFor = settlementId
            return nil
        } catch {
            return message(error, L10n.settlementCategoriesFailed)
        }
    }

    func fetchAvailableAdvances() async -> ([SettlementAdvance]?, String?) {
        do {
            let response = try await api.get("/settlements/available-expenses", queryParameters: ["per_page": 100])
            return (list(response).map { SettlementAdvance.fromJson($0) }, nil)
        } catch {
            return (nil, message(error, L10n.settlementLoadFailed))
        }
    }

    func createFromAdvance(_ advance: SettlementAdvance) async -> (SettlementModel?, String?) {
        do {
            let response = try await api.post("/settlements", data: ["expense_id": advance.id])
            guard let data = object(response) else { return (nil, L10n.settlementCreateFailed) }
            let settlement = SettlementModel.fromJson(data)
            current = settlement
            self.advance = advance
            details = []
            actions = []
            Task { await fetchSettlements() }
            return (settlement, nil)
        } catch {
            return (nil, message(error, L10n.settlementCreateFailed))
        }
    }

    private func run(id: Int, refreshList: Bool = true, errorMessage: ((Error) -> String?)? = nil, _ action: () async throws -> Void) async -> String? {
        if isBusy { return L10n.settlementActionFailed }
        isBusy = true
        defer { isBusy = false }
        do {
            try await action()
            await fetchDetail(id, silent: true)
            if refreshList { Task { await fetchSettlements() } }
            return nil
        } catch {
            return errorMessage?(error) ?? message(error, L10n.settlementActionFailed)
        }
    }

    func saveDetail(settlementId: Int, detailId: Int?, categoryId: Int, remarks: String, amount: Double, estdate: String, bill: BillUpload? = nil) async -> (String?, String?) {
        let body: JSON = [
            "category_id": categoryId,
            "remarks": remarks,
            "amount": amount.truncatingRemainder(dividingBy: 1) == 0 ? Int(amount) as Any : amount as Any,
            "estdate": estdate,
        ]
        var billWarning: String?
        let createError: ((Error) -> String?)? = bill != nil && detailId == nil ? { billRequestError($0) } : nil
        let error = await run(id: settlementId, errorMessage: createError) {
            guard let detailId else {
                let response: ApiResponse
                if let bill {
                    response = try await api.upload("/settlements/\(settlementId)/details", formData: try billFormData(body, bill))
                } else {
                    response = try await api.post("/settlements/\(settlementId)/details", data: body)
                }
                if bill != nil, let saved = object(response), SettlementDetailModel.fromJson(saved).bill == nil {
                    billWarning = L10n.financeBillUnavailable
                }
                return
            }
            _ = try await api.put("/settlements/details/\(detailId)", data: body)
            guard let bill else { return }
            do {
                _ = try await api.upload("/settlements/details/\(detailId)/bill", formData: try billFormData([:], bill))
            } catch {
                billWarning = billErrorMessage(error)
            }
        }
        return (error, error == nil ? billWarning : nil)
    }

    func uploadDetailBill(settlementId: Int, detailId: Int, bill: BillUpload) async -> String? {
        await run(id: settlementId, errorMessage: { billErrorMessage($0) }) {
            _ = try await api.upload("/settlements/details/\(detailId)/bill", formData: try billFormData([:], bill))
        }
    }

    func deleteDetailBill(settlementId: Int, detailId: Int) async -> String? {
        await run(id: settlementId, errorMessage: { billErrorMessage($0) }) {
            _ = try await api.delete("/settlements/details/\(detailId)/bill")
        }
    }

    func deleteDetail(settlementId: Int, detailId: Int) async -> String? {
        await run(id: settlementId) {
            _ = try await api.delete("/settlements/details/\(detailId)")
        }
    }

    func submit(_ id: Int, remarks: String) async -> String? {
        await run(id: id) {
            var generateError: ApiException?
            do {
                _ = try await api.post("/settlements/\(id)/generate-approval")
            } catch let e as ApiException {
                if e.statusCode != 422 { throw e }
                generateError = e
            }
            do {
                _ = try await api.post("/settlements/\(id)/submit", data: remarks.isEmpty ? JSON() : ["remarks": remarks])
            } catch {
                if let generateError { throw generateError }
                throw error
            }
        }
    }

    func runAction(_ id: Int, action: SettlementAction, remarks: String) async -> String? {
        await run(id: id) {
            var body: JSON = ["action_id": action.actionId]
            if !remarks.isEmpty { body["remarks"] = remarks }
            _ = try await api.post("/settlements/\(id)/approval-action", data: body)
        }
    }

    func copy(_ id: Int) async -> (SettlementModel?, String?) {
        if isBusy { return (nil, L10n.settlementActionFailed) }
        isBusy = true
        defer { isBusy = false }
        do {
            let response = try await api.post("/settlements/\(id)/copy")
            let data = object(response)
            Task { await fetchSettlements() }
            return (data.map { SettlementModel.fromJson($0) }, data == nil ? L10n.settlementActionFailed : nil)
        } catch {
            return (nil, message(error, L10n.settlementActionFailed))
        }
    }

    func delete(_ id: Int) async -> String? {
        if isBusy { return L10n.settlementActionFailed }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await api.delete("/settlements/\(id)")
            items.removeAll { $0.id == id }
            total = max(0, total - 1)
            return nil
        } catch {
            return message(error, L10n.settlementActionFailed)
        }
    }
}
