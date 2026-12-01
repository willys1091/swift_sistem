import Foundation
import Observation

struct TicketFilter: Equatable {
    struct Unset {}

    static let unset = Unset()

    let status: String?
    let from: String?
    let to: String?
    let sort: String
    let order: String
    let search: String?

    init(
        status: String? = nil,
        from: String? = nil,
        to: String? = nil,
        sort: String = "created_at",
        order: String = "desc",
        search: String? = nil
    ) {
        self.status = status
        self.from = from
        self.to = to
        self.sort = sort
        self.order = order
        self.search = search
    }

    func copyWith(
        status: Any? = TicketFilter.unset,
        from: Any? = TicketFilter.unset,
        to: Any? = TicketFilter.unset,
        sort: Any? = TicketFilter.unset,
        order: Any? = TicketFilter.unset,
        search: Any? = TicketFilter.unset
    ) -> TicketFilter {
        TicketFilter(
            status: status is Unset ? self.status : status as? String,
            from: from is Unset ? self.from : from as? String,
            to: to is Unset ? self.to : to as? String,
            sort: sort is Unset ? self.sort : (sort as? String) ?? self.sort,
            order: order is Unset ? self.order : (order as? String) ?? self.order,
            search: search is Unset ? self.search : search as? String
        )
    }

    func toQueryParams() -> QueryParams {
        var p = QueryParams()
        if let status { p["status"] = status }
        if let from { p["from"] = from }
        if let to { p["to"] = to }
        if let search, !search.isEmpty { p["search"] = search }
        p["scope"] = "mine"
        p["sort"] = sort
        p["order"] = order
        return p
    }

    var activeCount: Int {
        var c = 0
        if status != nil { c += 1 }
        if from != nil || to != nil { c += 1 }
        if sort != "created_at" || order != "desc" { c += 1 }
        return c
    }

    var hasActiveFilter: Bool { activeCount > 0 || (search.map { !$0.isEmpty } ?? false) }
}

@Observable
final class TicketViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var tickets: [TicketModel] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var error: String?
    private var currentPage = 1
    private var lastPage = 1
    private(set) var total = 0
    private(set) var filter = TicketFilter()

    private(set) var currentTicket: TicketModel?
    private(set) var isLoadingDetail = false
    private(set) var detailError: String?

    private(set) var replies: [TicketReplyModel] = []
    private(set) var isLoadingReplies = false
    private(set) var isSendingReply = false

    private(set) var ticketTags: [TicketTagModel] = []
    private(set) var isLoadingTags = false
    private(set) var tagCatalog: [TicketRefModel] = []
    private(set) var isLoadingTagCatalog = false

    private(set) var formOptions: TicketFormOptions?
    private(set) var isLoadingFormOptions = false
    private(set) var formOptionsError: String?

    var hasMore: Bool { currentPage < lastPage }

    var currentUserId: Int? {
        let entity = storage.getSelectedEntity()
        return JsonParser.toInt(entity?["id"])
    }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func fetchTickets(refresh: Bool = true) async {
        if refresh {
            currentPage = 1
            tickets.removeAll()
            isLoading = true
            self.error = nil
        } else {
            if !hasMore || isLoadingMore { return }
            isLoadingMore = true
        }

        do {
            var params: QueryParams = [
                "page": refresh ? 1 : currentPage + 1,
                "per_page": 15,
            ]
            params.addAll(filter.toQueryParams())

            let response = try await api.get("/tickets", queryParameters: params)

            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                let meta = JsonParser.pageMeta(raw)

                let items = dataList
                    .compactMap { $0 as? JSON }
                    .map { TicketModel.fromJson($0) }

                if refresh {
                    tickets.removeAll()
                    currentPage = 1
                } else {
                    currentPage += 1
                }
                tickets.append(contentsOf: items)
                lastPage = JsonParser.toInt(meta["last_page"]) ?? 1
                total = JsonParser.toInt(meta["total"]) ?? tickets.count
            }
        } catch let e as ApiException {
            self.error = extractError(e, L10n.ticketListLoadFailed)
            debugLog("fetchTickets error: \(e.dioString)")
        } catch {
            debugLog("fetchTickets error: \(error)")
        }
        isLoading = false
        isLoadingMore = false
    }

    func applyFilter(_ newFilter: TicketFilter) {
        filter = newFilter
        currentPage = 1
        tickets.removeAll()
        isLoading = true
        self.error = nil
        Task { await fetchTickets() }
    }

    func clearFilter() {
        filter = TicketFilter()
        currentPage = 1
        tickets.removeAll()
        isLoading = true
        self.error = nil
        Task { await fetchTickets() }
    }

    func setSearch(_ query: String) {
        filter = filter.copyWith(search: query.isEmpty ? nil : query)
        currentPage = 1
        tickets.removeAll()
        isLoading = true
        self.error = nil
        Task { await fetchTickets() }
    }

    func fetchTicketDetail(_ id: Int) async {
        currentTicket = nil
        isLoadingDetail = true
        detailError = nil
        replies.removeAll()
        ticketTags.removeAll()

        do {
            let response = try await api.get("/tickets/\(id)")
            if response.statusCode == 200 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                currentTicket = TicketModel.fromJson(data)
            }
        } catch let e as ApiException {
            detailError = extractError(e, L10n.ticketLoadFailed)
            debugLog("fetchTicketDetail error: \(e.dioString)")
        } catch {
            debugLog("fetchTicketDetail error: \(error)")
        }
        isLoadingDetail = false

        if currentTicket != nil {
            await fetchReplies(id)
            await fetchTicketTags(id)
        }
    }

    func fetchReplies(_ ticketId: Int) async {
        isLoadingReplies = true

        do {
            let response = try await api.get(
                "/tickets/\(ticketId)/replies",
                queryParameters: ["per_page": 100]
            )
            if response.statusCode == 200 {
                let raw = response.data
                let dataList = (raw as? JSON).map { $0["data"] as? [Any] ?? [] } ?? []
                replies.removeAll()
                replies.append(contentsOf: dataList
                    .compactMap { $0 as? JSON }
                    .map { TicketReplyModel.fromJson($0) })
            }
        } catch let e as ApiException {
            debugLog("fetchReplies error: \(e.dioString)")
        } catch {
            debugLog("fetchReplies error: \(error)")
        }
        isLoadingReplies = false
    }

    func addReply(_ ticketId: Int, _ message: String) async -> (Bool, String?) {
        isSendingReply = true
        defer { isSendingReply = false }
        do {
            let response = try await api.post(
                "/tickets/\(ticketId)/replies",
                data: ["message": message]
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                replies.append(TicketReplyModel.fromJson(data))
                return (true, nil)
            }
            return (false, L10n.ticketReplyFailed)
        } catch let e as ApiException {
            debugLog("addReply error: \(e.responseDataString)")
            return (false, extractError(e, L10n.ticketReplyFailed))
        } catch {
            debugLog("addReply error: \(error)")
            return (false, L10n.ticketReplyFailed)
        }
    }

    func updateReply(_ ticketId: Int, _ replyId: Int, _ message: String) async -> (Bool, String?) {
        do {
            let response = try await api.put(
                "/tickets/\(ticketId)/replies/\(replyId)",
                data: ["message": message]
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                let updated = TicketReplyModel.fromJson(data)
                if let idx = replies.firstIndex(where: { $0.id == replyId }) {
                    replies[idx] = updated
                }
                return (true, nil)
            }
            return (false, L10n.discussionErrorUpdateReply)
        } catch let e as ApiException {
            debugLog("updateReply error: \(e.responseDataString)")
            return (false, extractError(e, L10n.discussionErrorUpdateReply))
        } catch {
            debugLog("updateReply error: \(error)")
            return (false, L10n.discussionErrorUpdateReply)
        }
    }

    func deleteReply(_ ticketId: Int, _ replyId: Int) async -> (Bool, String?) {
        do {
            let response = try await api.delete("/tickets/\(ticketId)/replies/\(replyId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                replies.removeAll { $0.id == replyId }
                return (true, nil)
            }
            return (false, L10n.discussionErrorDeleteReply)
        } catch let e as ApiException {
            debugLog("deleteReply error: \(e.responseDataString)")
            return (false, extractError(e, L10n.discussionErrorDeleteReply))
        } catch {
            debugLog("deleteReply error: \(error)")
            return (false, L10n.discussionErrorDeleteReply)
        }
    }

    func deleteTicket(_ id: Int) async -> (Bool, String?) {
        do {
            let response = try await api.delete("/tickets/\(id)")
            if response.statusCode == 200 || response.statusCode == 204 {
                tickets.removeAll { $0.id == id }
                total = Swift.max(0, Swift.min(total - 1, total))
                return (true, nil)
            }
            return (false, L10n.ticketDeleteFailed)
        } catch let e as ApiException {
            debugLog("deleteTicket error: \(e.responseDataString)")
            return (false, extractError(e, L10n.ticketDeleteFailed))
        } catch {
            debugLog("deleteTicket error: \(error)")
            return (false, L10n.ticketDeleteFailed)
        }
    }

    func fetchFormOptions(force: Bool = false) async {
        if formOptions != nil && !force { return }
        isLoadingFormOptions = true
        formOptionsError = nil

        do {
            let response = try await api.get("/tickets/form-options")
            if response.statusCode == 200 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                formOptions = TicketFormOptions.fromJson(data)
            }
        } catch let e as ApiException {
            formOptionsError = extractError(e, L10n.financeRequestOptionsFailed)
            debugLog("fetchFormOptions error: \(e.responseDataString)")
        } catch {
            debugLog("fetchFormOptions error: \(error)")
        }
        isLoadingFormOptions = false
    }

    func createTicket(_ data: [String: Any?]) async -> (Bool, Int?, String?) {
        do {
            let response = try await api.post("/tickets", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let ticketData = raw["data"] as? JSON ?? raw
                let id = JsonParser.toInt(ticketData["id"])
                await fetchTickets()
                return (true, id, nil)
            }
            return (false, nil, L10n.ticketCreateFailed)
        } catch let e as ApiException {
            debugLog("createTicket error: \(e.responseDataString)")
            return (false, nil, extractError(e, L10n.ticketCreateFailed))
        } catch {
            debugLog("createTicket error: \(error)")
            return (false, nil, L10n.ticketCreateFailed)
        }
    }

    func updateTicket(_ id: Int, _ data: [String: Any?]) async -> (Bool, String?) {
        do {
            let response = try await api.put("/tickets/\(id)", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let ticketData = raw["data"] as? JSON ?? raw
                let updated = TicketModel.fromJson(ticketData)
                if currentTicket?.id == id { currentTicket = updated }
                if let idx = tickets.firstIndex(where: { $0.id == id }) {
                    tickets[idx] = updated
                }
                return (true, nil)
            }
            return (false, L10n.ticketUpdateFailed)
        } catch let e as ApiException {
            debugLog("updateTicket error: \(e.responseDataString)")
            return (false, extractError(e, L10n.ticketUpdateFailed))
        } catch {
            debugLog("updateTicket error: \(error)")
            return (false, L10n.ticketUpdateFailed)
        }
    }

    func updateTicketStatus(_ id: Int, _ status: String) async -> (Bool, String?) {
        do {
            let response = try await api.put("/tickets/\(id)", data: ["status": status])
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                let updated = TicketModel.fromJson(data)
                if currentTicket?.id == id { currentTicket = updated }
                if let idx = tickets.firstIndex(where: { $0.id == id }) {
                    tickets[idx] = updated
                }
                return (true, nil)
            }
            return (false, L10n.ticketStatusUpdateFailed)
        } catch let e as ApiException {
            debugLog("updateTicketStatus error: \(e.responseDataString)")
            return (false, extractError(e, L10n.ticketStatusUpdateFailed))
        } catch {
            debugLog("updateTicketStatus error: \(error)")
            return (false, L10n.ticketStatusUpdateFailed)
        }
    }

    func fetchTicketTags(_ ticketId: Int) async {
        isLoadingTags = true
        do {
            let response = try await api.get("/tickets/\(ticketId)/tags")
            if response.statusCode == 200 {
                let raw = response.data
                let dataList = (raw as? JSON).map { $0["data"] as? [Any] ?? [] } ?? []
                ticketTags.removeAll()
                ticketTags.append(contentsOf: dataList
                    .compactMap { $0 as? JSON }
                    .map { TicketTagModel.fromJson($0) })
            }
        } catch let e as ApiException {
            debugLog("fetchTicketTags error: \(e.dioString)")
        } catch {
            debugLog("fetchTicketTags error: \(error)")
        }
        isLoadingTags = false
    }

    func fetchTagCatalog(force: Bool = false) async {
        if !tagCatalog.isEmpty && !force { return }
        isLoadingTagCatalog = true
        do {
            let response = try await api.get("/tickets/tags", queryParameters: ["per_page": 100])
            if response.statusCode == 200 {
                let raw = response.data
                let dataList = (raw as? JSON).map { $0["data"] as? [Any] ?? [] } ?? []
                tagCatalog = dataList
                    .compactMap { $0 as? JSON }
                    .map { TicketRefModel.fromJson($0) }
            }
        } catch let e as ApiException {
            debugLog("fetchTagCatalog error: \(e.dioString)")
        } catch {
            debugLog("fetchTagCatalog error: \(error)")
        }
        isLoadingTagCatalog = false
    }

    func assignTags(_ ticketId: Int, _ tagIds: [Int]) async -> (Bool, String?) {
        if tagIds.isEmpty { return (true, nil) }
        do {
            let response = try await api.post("/tickets/\(ticketId)/tag", data: ["tag_ids": tagIds])
            if response.statusCode == 200 || response.statusCode == 201 {
                await fetchTicketTags(ticketId)
                return (true, nil)
            }
            return (false, L10n.ticketTagFailed)
        } catch let e as ApiException {
            debugLog("assignTags error: \(e.responseDataString)")
            return (false, extractError(e, L10n.ticketTagFailed))
        } catch {
            debugLog("assignTags error: \(error)")
            return (false, L10n.ticketTagFailed)
        }
    }

    func removeTag(_ ticketId: Int, _ assignmentId: Int) async -> (Bool, String?) {
        do {
            let response = try await api.delete("/tickets/\(ticketId)/tags/\(assignmentId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                ticketTags.removeAll { $0.id == assignmentId }
                return (true, nil)
            }
            return (false, L10n.ticketTagFailed)
        } catch let e as ApiException {
            debugLog("removeTag error: \(e.responseDataString)")
            return (false, extractError(e, L10n.ticketTagFailed))
        } catch {
            debugLog("removeTag error: \(error)")
            return (false, L10n.ticketTagFailed)
        }
    }

    private func extractError(_ e: ApiException, _ fallback: String) -> String {
        let data = e.responseData
        if let data = data as? JSON {
            let errors = data["errors"]
            if let errors = errors as? JSON, !errors.isEmpty {
                return e.orderedEntries(errors, at: "errors").map(\.value)
                    .flatMap { v -> [Any] in (v as? [Any]) ?? [v] }
                    .map { $0 is NSNull ? "null" : JsonParser.dartString($0) }
                    .joined(separator: "\n")
            }
            let msg = data["message"]
            if let msg = msg as? String, !msg.isEmpty { return msg }
        }
        return e.message ?? fallback
    }
}

private extension ApiException {
    var dioString: String {
        let pretty: String
        switch type {
        case .connectionTimeout: pretty = "connection timeout"
        case .sendTimeout: pretty = "send timeout"
        case .receiveTimeout: pretty = "receive timeout"
        case .badCertificate: pretty = "bad certificate"
        case .badResponse: pretty = "bad response"
        case .cancel: pretty = "request cancelled"
        case .connectionError: pretty = "connection error"
        case .unknown: pretty = "unknown"
        }
        var s = "DioException [\(pretty)]: \(message ?? "null")"
        if let message {
            s += "\nError: \(message)"
        }
        return s
    }

    var responseDataString: String {
        responseData.map { JsonParser.dartString($0) } ?? "null"
    }
}
