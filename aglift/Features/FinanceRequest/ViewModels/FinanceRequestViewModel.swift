import Foundation
import Observation

@Observable
final class FinanceRequestRegistry {
    @ObservationIgnored private var providers: [FinanceRequestKind: FinanceRequestViewModel] = [:]
    @ObservationIgnored private let api: ApiService
    @ObservationIgnored private let storage: StorageService

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func of(_ kind: FinanceRequestKind) -> FinanceRequestViewModel {
        if let provider = providers[kind] { return provider }
        let provider = FinanceRequestViewModel(kind: kind, api: api)
        providers[kind] = provider
        return provider
    }

    func resetAll() {
        for provider in providers.values {
            provider.reset()
        }
    }
}

private struct FinanceRequestStateError: Error, CustomStringConvertible {
    let description: String
}

@Observable
final class FinanceRequestViewModel {
    let kind: FinanceRequestKind
    @ObservationIgnored private let api: ApiService

    private(set) var items: [FinanceRequestModel] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var error: String?
    private(set) var unavailable = false
    private var currentPage = 1
    private var lastPage = 1
    private(set) var total = 0
    private(set) var status: String?
    private(set) var search = ""
    private var listGeneration = 0

    private(set) var current: FinanceRequestModel?
    private(set) var actions: [SettlementAction] = []
    private(set) var isLoadingDetail = false
    private(set) var detailError: String?
    private(set) var isBusy = false

    private(set) var detailCategories: [SettlementCategory] = []
    private(set) var options: FinanceFormOptions?

    var hasMore: Bool { currentPage < lastPage }

    var detailsTotal: Double { current?.details.reduce(0) { $0 + $1.amount } ?? 0 }

    init(kind: FinanceRequestKind, api: ApiService) {
        self.kind = kind
        self.api = api
    }

    func detailCategoryName(_ id: Int?) -> String? {
        for c in detailCategories where c.id == id {
            return c.name
        }
        return nil
    }

    func reset() {
        listGeneration += 1
        items.removeAll()
        isLoading = false
        isLoadingMore = false
        error = nil
        unavailable = false
        currentPage = 1
        lastPage = 1
        total = 0
        current = nil
        actions = []
        detailError = nil
        detailCategories = []
        options = nil
    }

    private var title: String { kind.title }

    private func message(_ error: Error, _ fallback: String) -> String {
        if let e = error as? ApiException {
            if let data = e.responseData as? JSON {
                if let message = data["message"] as? String, !message.isEmpty { return message }
                if let errors = data["errors"] as? JSON, !errors.isEmpty {
                    let first = e.orderedEntries(errors, at: "errors").first?.value
                    if let list = first as? [Any], let head = list.first { return JsonParser.dartString(head) }
                    if let string = first as? String { return string }
                }
            }
            return e.message ?? fallback
        }
        return fallback
    }

    private func isMissingRoute(_ error: Error) -> Bool {
        (error as? ApiException)?.statusCode == 404
    }

    private func list(_ data: Any?) -> [JSON] {
        let raw: Any?
        if let map = data as? JSON {
            raw = map["data"]
        } else {
            raw = data
        }
        return (raw as? [Any] ?? []).compactMap { $0 as? JSON }
    }

    private func object(_ data: Any?) -> JSON? {
        (data as? JSON)?["data"] as? JSON
    }

    func fetchList(refresh: Bool = true) async {
        if refresh {
            listGeneration += 1
            isLoading = true
            error = nil
        } else {
            if !hasMore || isLoadingMore || isLoading { return }
            isLoadingMore = true
        }
        let generation = listGeneration

        do {
            var params: QueryParams = [
                "page": refresh ? 1 : currentPage + 1,
                "per_page": 15,
                "scope": "mine",
            ]
            if let status { params["status"] = status }
            if !search.isEmpty { params["search"] = search }
            let response = try await api.get("/\(kind.path)", queryParameters: params)
            if generation != listGeneration { return }
            let fetched = list(response.data).map { FinanceRequestModel.fromJson(kind, $0) }
            let meta = JsonParser.pageMeta(response.data)
            if refresh {
                items.removeAll()
                currentPage = 1
            } else {
                currentPage += 1
            }
            items.append(contentsOf: fetched)
            lastPage = JsonParser.toInt(meta["last_page"]) ?? currentPage
            total = JsonParser.toInt(meta["total"]) ?? items.count
            unavailable = false
        } catch {
            if generation != listGeneration { return }
            if isMissingRoute(error) {
                unavailable = true
            } else if refresh {
                self.error = message(error, L10n.financeRequestLoadFailed(title))
            }
            debugLog("fetch \(kind.path) error: \(error)")
        }
        if generation == listGeneration {
            isLoading = false
            isLoadingMore = false
        }
    }

    func setStatus(_ value: String?) {
        if status == value { return }
        status = value
        Task { await fetchList() }
    }

    func setSearch(_ query: String) {
        if search == query { return }
        search = query
        Task { await fetchList() }
    }

    func fetchDetail(_ id: Int, silent: Bool = false) async {
        if !silent {
            isLoadingDetail = true
            detailError = nil
            if current?.id != id {
                current = nil
                actions = []
            }
        }

        do {
            let response = try await api.get("/\(kind.path)/\(id)")
            guard let data = object(response.data) else { throw FinanceRequestStateError(description: "Bad state: empty \(kind.path)") }
            let model = FinanceRequestModel.fromJson(kind, data)
            current = model
            replaceInList(model)
            let needsCategories = model.isDetail && detailCategories.isEmpty
            async let actionsTask: Void = loadActions(model)
            async let categoriesTask: String? = needsCategories ? fetchDetailCategories() : nil
            _ = await (actionsTask, categoriesTask)
        } catch {
            if !silent || current == nil { detailError = message(error, L10n.financeRequestDetailLoadFailed) }
            debugLog("fetch \(kind.path) detail error: \(error)")
        }
        isLoadingDetail = false
    }

    private func loadActions(_ model: FinanceRequestModel) async {
        actions = []
        guard model.isInApproval else { return }
        do {
            let response = try await api.get("/\(kind.path)/\(model.id)/available-action")
            actions = list(response.data).map { SettlementAction.fromJson($0) }.filter { $0.actionId != 0 }
        } catch {
            debugLog("fetch \(kind.path) actions error: \(error)")
        }
    }

    private func replaceInList(_ model: FinanceRequestModel) {
        if let index = items.firstIndex(where: { $0.id == model.id }) {
            items[index] = model
        }
    }

    @discardableResult
    func fetchDetailCategories() async -> String? {
        do {
            let response = try await api.get("/\(kind.path)/category-details")
            detailCategories = list(response.data).map { SettlementCategory.fromJson($0) }
            return nil
        } catch {
            return message(error, L10n.settlementCategoriesFailed)
        }
    }

    @discardableResult
    func fetchOptions(force: Bool = false) async -> String? {
        if options != nil && !force { return nil }
        do {
            let response = try await api.get("/\(kind.path)/form-options")
            guard let data = object(response.data) else { return L10n.financeRequestOptionsFailed }
            options = FinanceFormOptions.fromJson(data)
            return nil
        } catch {
            return message(error, L10n.financeRequestOptionsFailed)
        }
    }

    private func model(_ data: Any?) -> FinanceRequestModel? {
        object(data).map { FinanceRequestModel.fromJson(kind, $0) }
    }

    func save(_ body: [String: Any?], id: Int? = nil, bill: BillUpload? = nil, removeBill: Bool = false) async -> (FinanceRequestModel?, String?, String?) {
        if isBusy { return (nil, L10n.settlementActionFailed, nil) }
        isBusy = true
        defer { isBusy = false }
        do {
            var saved: FinanceRequestModel?
            var billWarning: String?
            if let id {
                let response = try await api.put("/\(kind.path)/\(id)", data: body)
                saved = model(response.data)
                if let base = saved, bill != nil || removeBill {
                    do {
                        if let bill {
                            let uploaded = try await api.upload("/\(kind.path)/\(id)/bill", formData: try billFormData([:], bill))
                            saved = model(uploaded.data) ?? base
                        } else {
                            _ = try await api.delete("/\(kind.path)/\(id)/bill")
                            if let refreshed = try? await api.get("/\(kind.path)/\(id)") {
                                saved = model(refreshed.data) ?? base
                            }
                        }
                    } catch {
                        billWarning = billErrorMessage(error)
                    }
                }
            } else {
                let response: ApiResponse
                if let bill {
                    response = try await api.upload("/\(kind.path)", formData: try billFormData(body, bill))
                } else {
                    response = try await api.post("/\(kind.path)", data: body)
                }
                saved = model(response.data)
                if let created = saved, bill != nil, created.bill == nil { billWarning = L10n.financeBillUnavailable }
            }
            guard let saved else { return (nil, L10n.settlementActionFailed, nil) }
            current = saved
            actions = []
            if saved.isDetail && detailCategories.isEmpty { Task { await fetchDetailCategories() } }
            Task { await fetchList() }
            return (saved, nil, billWarning)
        } catch {
            let billError = bill != nil && id == nil ? billRequestError(error) : nil
            return (nil, billError ?? message(error, L10n.settlementActionFailed), nil)
        }
    }

    func uploadBill(_ id: Int, _ bill: BillUpload) async -> String? {
        await run(id: id, errorMessage: { billErrorMessage($0) }) {
            _ = try await api.upload("/\(kind.path)/\(id)/bill", formData: try billFormData([:], bill))
        }
    }

    func deleteBill(_ id: Int) async -> String? {
        await run(id: id, errorMessage: { billErrorMessage($0) }) {
            _ = try await api.delete("/\(kind.path)/\(id)/bill")
        }
    }

    private func run(id: Int, refreshList: Bool = true, errorMessage: ((Error) -> String?)? = nil, _ action: () async throws -> Void) async -> String? {
        if isBusy { return L10n.settlementActionFailed }
        isBusy = true
        defer { isBusy = false }
        do {
            try await action()
            await fetchDetail(id, silent: true)
            if refreshList { Task { await fetchList() } }
            return nil
        } catch {
            return errorMessage?(error) ?? message(error, L10n.settlementActionFailed)
        }
    }

    func saveDetail(headerId: Int, detailId: Int? = nil, categoryId: Int, remarks: String, amount: Double, estdate: String) async -> String? {
        let body: JSON = [
            "category_id": categoryId,
            "remarks": remarks,
            "amount": amount.truncatingRemainder(dividingBy: 1) == 0 ? Int(amount) as Any : amount as Any,
            "estdate": estdate,
        ]
        return await run(id: headerId) {
            if let detailId {
                _ = try await api.put("/\(kind.path)/details/\(detailId)", data: body)
            } else {
                _ = try await api.post("/\(kind.path)/\(headerId)/details", data: body)
            }
        }
    }

    func deleteDetail(headerId: Int, detailId: Int) async -> String? {
        await run(id: headerId) {
            _ = try await api.delete("/\(kind.path)/details/\(detailId)")
        }
    }

    func submit(_ id: Int, remarks: String) async -> String? {
        await run(id: id) {
            var generateError: ApiException?
            do {
                _ = try await api.post("/\(kind.path)/\(id)/generate-approval")
            } catch let e as ApiException {
                if e.statusCode != 422 { throw e }
                generateError = e
            }
            do {
                _ = try await api.post("/\(kind.path)/\(id)/submit", data: remarks.isEmpty ? JSON() : ["remarks": remarks])
            } catch let e as ApiException {
                if let generateError { throw generateError }
                throw e
            }
        }
    }

    func runAction(_ id: Int, action: SettlementAction, remarks: String) async -> String? {
        await run(id: id) {
            var body: JSON = ["action_id": action.actionId]
            if !remarks.isEmpty { body["remarks"] = remarks }
            _ = try await api.post("/\(kind.path)/\(id)/approval-action", data: body)
        }
    }

    func copy(_ id: Int) async -> (FinanceRequestModel?, String?) {
        if isBusy { return (nil, L10n.settlementActionFailed) }
        isBusy = true
        defer { isBusy = false }
        do {
            let response = try await api.post("/\(kind.path)/\(id)/copy")
            let data = object(response.data)
            Task { await fetchList() }
            guard let data else { return (nil, L10n.settlementActionFailed) }
            return (FinanceRequestModel.fromJson(kind, data), nil)
        } catch {
            return (nil, message(error, L10n.settlementActionFailed))
        }
    }

    func delete(_ id: Int) async -> String? {
        if isBusy { return L10n.settlementActionFailed }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await api.delete("/\(kind.path)/\(id)")
            items.removeAll { $0.id == id }
            total = min(max(total - 1, 0), 1 << 30)
            if current?.id == id { current = nil }
            return nil
        } catch {
            return message(error, L10n.settlementActionFailed)
        }
    }
}
