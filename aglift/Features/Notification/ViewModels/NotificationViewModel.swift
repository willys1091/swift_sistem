import Foundation
import Observation

@Observable
final class NotificationViewModel {
    static let latestLimit = 3
    static let pageSize = 15

    private let api: ApiService
    private let storage: StorageService
    private var generation = 0
    private var listGeneration = 0

    private(set) var items: [NotificationModel] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var error: String?
    private(set) var errorStatusCode: Int?
    private var currentPage = 1
    private var lastPage = 1
    private(set) var total = 0
    private(set) var unreadOnly = false
    @ObservationIgnored private var loadMoreStalled = false

    private(set) var latest: [NotificationModel] = []
    private(set) var latestLoaded = false
    private(set) var isLoadingLatest = false
    private(set) var latestError: String?

    private(set) var unreadCount: Int?
    private(set) var unavailable = false
    private(set) var isMarkingAll = false
    @ObservationIgnored private var pendingWrites: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var writeSeq = 0
    @ObservationIgnored private var readIds = Set<String>()
    @ObservationIgnored private var readAllAt: DateTime?

    var hasMore: Bool { currentPage < lastPage }
    var hasUnread: Bool { (unreadCount ?? 0) > 0 || items.contains { !$0.isRead } || latest.contains { !$0.isRead } }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func resetState() {
        generation += 1
        listGeneration += 1
        items.removeAll()
        isLoading = false
        isLoadingMore = false
        error = nil
        errorStatusCode = nil
        currentPage = 1
        lastPage = 1
        total = 0
        unreadOnly = false
        loadMoreStalled = false
        latest = []
        latestLoaded = false
        isLoadingLatest = false
        latestError = nil
        unreadCount = nil
        unavailable = false
        isMarkingAll = false
        readIds.removeAll()
        readAllAt = nil
    }

    private func parseList(_ response: ApiResponse) -> [NotificationModel] {
        let raw = response.data is JSON ? response.json["data"] : response.data
        guard let list = raw as? [Any] else { return [] }
        return list.compactMap { $0 as? JSON }.map { NotificationModel.fromJson($0) }
    }

    private func isMissing(_ error: Error) -> Bool {
        (error as? ApiException)?.statusCode == 404
    }

    private func raceProbe() -> () -> Bool {
        let seq = writeSeq
        let hadPending = !pendingWrites.isEmpty
        return { hadPending || seq != self.writeSeq }
    }

    private func withLocalReads(_ list: [NotificationModel]) -> [NotificationModel] {
        let readAllAt = self.readAllAt
        let now = DateTime.now()
        return list.map { n in
            let readLocally = readIds.contains(n.id) ||
                (readAllAt != nil && n.createdAt != nil && !n.createdAt!.isAfter(readAllAt!))
            return !n.isRead && readLocally ? n.withReadAt(now) : n
        }
    }

    private func nextPage() -> Int {
        if !unreadOnly { return currentPage + 1 }
        let stillUnread = items.filter { !$0.isRead }.count
        let page = stillUnread / NotificationViewModel.pageSize + 1
        return loadMoreStalled && page <= currentPage ? currentPage + 1 : page
    }

    private func loadFailedMessage(_ error: Error) -> String {
        if let e = error as? ApiException { return e.message ?? L10n.notificationsLoadFailed }
        return L10n.notificationsLoadFailed
    }

    func fetchNotifications(refresh: Bool = true) async {
        if refresh {
            listGeneration += 1
            isLoading = true
            isLoadingMore = false
            error = nil
            errorStatusCode = nil
            loadMoreStalled = false
        } else {
            if !hasMore || isLoadingMore || isLoading { return }
            isLoadingMore = true
        }
        let generation = self.generation
        let listGeneration = self.listGeneration
        let unreadOnly = self.unreadOnly
        let page = refresh ? 1 : nextPage()
        let raced = raceProbe()
        let stale = { generation != self.generation || listGeneration != self.listGeneration }

        do {
            var params: QueryParams = [
                "page": page,
                "per_page": NotificationViewModel.pageSize,
            ]
            if unreadOnly { params["unread"] = 1 }
            let response = try await api.get("/notifications", queryParameters: params)
            if stale() { return }
            var fetched = parseList(response)
            if raced() { fetched = withLocalReads(fetched) }
            let meta = JsonParser.pageMeta(response.data)
            if refresh { items.removeAll() }
            var known = Set(items.map(\.id))
            let fresh = fetched.filter { known.insert($0.id).inserted }
            items.append(contentsOf: fresh)
            currentPage = page
            loadMoreStalled = !refresh && fresh.isEmpty
            lastPage = JsonParser.toInt(meta["last_page"]) ?? currentPage
            total = JsonParser.toInt(meta["total"]) ?? items.count
            unavailable = false
            if unreadOnly && refresh {
                if raced() {
                    Task { await fetchUnreadCount() }
                } else {
                    unreadCount = total
                }
            }
        } catch {
            if stale() { return }
            if refresh {
                self.error = loadFailedMessage(error)
                errorStatusCode = (error as? ApiException)?.statusCode
                if isMissing(error) { unavailable = true }
            }
            debugLog("fetchNotifications error: \(error)")
        }
        if !stale() {
            isLoading = false
            isLoadingMore = false
        }
    }

    func setUnreadOnly(_ value: Bool) {
        if unreadOnly == value { return }
        unreadOnly = value
        items.removeAll()
        total = 0
        currentPage = 1
        lastPage = 1
        loadMoreStalled = false
        Task { await fetchNotifications() }
    }

    private func awaitPendingWrites() async {
        while !pendingWrites.isEmpty {
            for task in Array(pendingWrites.values) {
                await task.value
            }
        }
    }

    private func track<T: Sendable>(_ work: @escaping () async -> T) async -> T {
        let key = UUID()
        let task = Task { await work() }
        pendingWrites[key] = Task { [weak self] in
            _ = await task.value
            self?.pendingWrites[key] = nil
        }
        return await task.value
    }

    func fetchUnreadCount() async {
        let generation = self.generation
        await awaitPendingWrites()
        if generation != self.generation { return }
        let raced = raceProbe()
        do {
            let response = try await api.get("/notifications/unread-count")
            if generation != self.generation { return }
            if raced() {
                await fetchUnreadCount()
                return
            }
            let payload = response.data is JSON ? response.json["data"] as? JSON : nil
            let count = payload.flatMap { JsonParser.toInt($0["unread"]) }
            if let count {
                unreadCount = count
                unavailable = false
            }
        } catch {
            if generation != self.generation { return }
            if isMissing(error) { unavailable = true }
            debugLog("fetchUnreadCount error: \(error)")
        }
    }

    func fetchLatest() async {
        let generation = self.generation
        isLoadingLatest = true
        latestError = nil
        await awaitPendingWrites()
        if generation != self.generation { return }
        let raced = raceProbe()
        do {
            let response = try await api.get("/notifications", queryParameters: [
                "page": 1,
                "per_page": NotificationViewModel.latestLimit,
            ])
            if generation != self.generation { return }
            let fetched = Array(parseList(response).prefix(NotificationViewModel.latestLimit))
            latest = raced() ? withLocalReads(fetched) : fetched
            latestLoaded = true
            unavailable = false
        } catch {
            if generation != self.generation { return }
            latestError = loadFailedMessage(error)
            if isMissing(error) { unavailable = true }
            debugLog("fetchLatestNotifications error: \(error)")
        }
        if generation == self.generation {
            isLoadingLatest = false
        }
    }

    func refreshSummary() async {
        async let count: Void = fetchUnreadCount()
        async let latest: Void = fetchLatest()
        _ = await (count, latest)
    }

    private func setReadAt(_ id: String, _ value: DateTime?) {
        for i in items.indices where items[i].id == id {
            items[i] = items[i].withReadAt(value)
        }
        latest = latest.map { $0.id == id ? $0.withReadAt(value) : $0 }
    }

    func markRead(_ notification: NotificationModel) async {
        if notification.isRead || notification.id.isEmpty { return }
        let generation = self.generation
        writeSeq += 1
        readIds.insert(notification.id)
        setReadAt(notification.id, DateTime.now())
        let decremented = unreadCount != nil && unreadCount! > 0
        if decremented { unreadCount = unreadCount! - 1 }
        let id = notification.id
        _ = await track { [weak self] in
            await self?.postRead(id, generation: generation, decremented: decremented)
        }
    }

    private func postRead(_ id: String, generation: Int, decremented: Bool) async {
        do {
            _ = try await api.post("/notifications/\(id)/read", data: JSON())
        } catch {
            if generation != self.generation { return }
            readIds.remove(id)
            setReadAt(id, nil)
            if decremented, let count = unreadCount { unreadCount = count + 1 }
            debugLog("markNotificationRead error: \(error)")
        }
    }

    func markAllRead() async -> Bool {
        if isMarkingAll { return false }
        let generation = self.generation
        let previousItems = items
        let previousLatest = latest
        let previousCount = unreadCount
        let previousTotal = total
        let previousReadAllAt = readAllAt
        let now = DateTime.now()
        isMarkingAll = true
        writeSeq += 1
        readAllAt = now
        for i in items.indices where !items[i].isRead {
            items[i] = items[i].withReadAt(now)
        }
        latest = latest.map { $0.isRead ? $0 : $0.withReadAt(now) }
        unreadCount = 0
        let api = self.api
        let failure: Error? = await track {
            do {
                _ = try await api.post("/notifications/read-all", data: JSON())
                return nil
            } catch {
                return error
            }
        }
        if generation != self.generation { return false }
        defer { isMarkingAll = false }
        if let failure {
            items = previousItems
            latest = previousLatest
            unreadCount = previousCount
            total = previousTotal
            readAllAt = previousReadAllAt
            debugLog("markAllNotificationsRead error: \(failure)")
            return false
        }
        if unreadOnly {
            listGeneration += 1
            isLoading = false
            isLoadingMore = false
            loadMoreStalled = false
            error = nil
            errorStatusCode = nil
            items.removeAll()
            total = 0
            currentPage = 1
            lastPage = 1
        }
        return true
    }
}
