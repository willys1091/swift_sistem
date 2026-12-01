import Foundation
import Observation

@Observable
final class DashboardViewModel {
    static let deadlineWeekDays = 7
    static let deadlineLimit = 5

    private let api: ApiService
    private let storage: StorageService

    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var data: DashboardData?

    private var generation = 0

    private(set) var overdueTasks: [TaskModel] = []
    private(set) var weekTasks: [TaskModel] = []
    private(set) var overdueTotal = 0
    private(set) var weekTotal = 0
    private(set) var deadlinesLoaded = false
    private(set) var isLoadingDeadlines = false
    private(set) var deadlinesFailed = false

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func resetState() {
        generation += 1
        data = nil
        errorMessage = nil
        isLoading = false
        overdueTasks = []
        weekTasks = []
        overdueTotal = 0
        weekTotal = 0
        deadlinesLoaded = false
        isLoadingDeadlines = false
        deadlinesFailed = false
    }

    func fetchDashboard() async {
        let deadlines = Task { await fetchDeadlines() }
        let generation = self.generation
        isLoading = true
        errorMessage = nil

        do {
            let response = try await api.get("/dashboard")
            if generation != self.generation { return }

            if response.statusCode == 200 {
                let result = DashboardResponse.fromJson(response.json, dataKeys: response.keyOrder("data"))
                data = result.data
            }
        } catch let e as ApiException {
            if generation != self.generation { return }
            errorMessage = e.message ?? L10n.generalError
            debugLog("Dashboard error: \(e.dioString)")
        } catch {
            if generation != self.generation { return }
            debugLog("Dashboard error: \(error)")
        }
        if generation == self.generation {
            isLoading = false
        }
        await deadlines.value
    }

    private func taskList(_ response: ApiResponse) -> [TaskModel] {
        let raw = response.data is JSON ? response.json["data"] : response.data
        guard let list = raw as? [Any] else { return [] }
        return list.compactMap { $0 as? JSON }.map { TaskModel.fromJson($0) }
    }

    func fetchDeadlines() async {
        let generation = self.generation
        isLoadingDeadlines = true

        do {
            async let overdueRequest = api.get("/tasks", queryParameters: [
                "scope": "assigned",
                "due": "overdue",
                "sort": "due_date",
                "order": "desc",
                "per_page": DashboardViewModel.deadlineLimit,
            ])
            async let weekRequest = api.get("/tasks", queryParameters: [
                "scope": "assigned",
                "due": "upcoming",
                "due_days": DashboardViewModel.deadlineWeekDays,
                "sort": "due_date",
                "order": "asc",
                "per_page": DashboardViewModel.deadlineLimit,
            ])
            let (overdueResponse, weekResponse) = try await (overdueRequest, weekRequest)
            if generation != self.generation { return }

            overdueTasks = taskList(overdueResponse)
            overdueTotal = JsonParser.toInt(JsonParser.pageMeta(overdueResponse.data)["total"]) ?? overdueTasks.count
            weekTasks = taskList(weekResponse)
            weekTotal = JsonParser.toInt(JsonParser.pageMeta(weekResponse.data)["total"]) ?? weekTasks.count
            deadlinesLoaded = true
            deadlinesFailed = false
        } catch {
            if generation != self.generation { return }
            deadlinesFailed = true
            debugLog("Dashboard deadlines error: \(error)")
        }
        if generation == self.generation {
            isLoadingDeadlines = false
        }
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
}
