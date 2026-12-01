import Foundation
import Observation

struct ProjectFilter: Equatable {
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
        status: String?? = .none,
        from: String?? = .none,
        to: String?? = .none,
        sort: String? = nil,
        order: String? = nil,
        search: String?? = .none
    ) -> ProjectFilter {
        ProjectFilter(
            status: status ?? self.status,
            from: from ?? self.from,
            to: to ?? self.to,
            sort: sort ?? self.sort,
            order: order ?? self.order,
            search: search ?? self.search
        )
    }

    func toQueryParams() -> QueryParams {
        var p = QueryParams()
        if let status { p["status"] = status }
        if let from { p["from"] = from }
        if let to { p["to"] = to }
        if let search, !search.isEmpty { p["search"] = search }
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
final class ProjectViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var projects: [ProjectModel] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var error: String?
    private var currentPage = 1
    private var lastPage = 1
    private(set) var total = 0
    private var listGeneration = 0
    private(set) var filter = ProjectFilter()

    private(set) var currentProject: ProjectModel?
    private(set) var isLoadingDetail = false
    private(set) var detailError: String?

    private(set) var milestones: [MilestoneModel] = []
    private(set) var isLoadingMilestones = false

    private(set) var members: [ProjectMemberModel] = []
    private(set) var isLoadingMembers = false

    private(set) var availableUsers: [ProjectMemberModel] = []
    private(set) var isLoadingAvailable = false

    var hasMore: Bool { currentPage < lastPage }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func fetchProjects(refresh: Bool = true) async {
        if refresh {
            listGeneration += 1
            isLoading = true
            self.error = nil
        } else {
            if !hasMore || isLoadingMore || isLoading { return }
            isLoadingMore = true
        }
        let generation = listGeneration

        do {
            var params: QueryParams = [
                "page": refresh ? 1 : currentPage + 1,
                "per_page": 15,
            ]
            params.addAll(filter.toQueryParams())

            let response = try await api.get("/projects", queryParameters: params)
            if generation != listGeneration { return }

            if response.statusCode == 200, let raw = response.data as? JSON {
                let dataList = raw["data"] as? [Any] ?? []
                let meta = JsonParser.pageMeta(raw)

                let items = dataList
                    .compactMap { $0 as? JSON }
                    .map { ProjectModel.fromJson($0) }

                if refresh {
                    projects.removeAll()
                    currentPage = 1
                } else {
                    currentPage += 1
                }
                projects.append(contentsOf: items)
                lastPage = JsonParser.toInt(meta["last_page"]) ?? 1
                total = JsonParser.toInt(meta["total"]) ?? projects.count
            }
        } catch let e as ApiException {
            if generation != listGeneration { return }
            self.error = L10n.projectLoadFailed
            debugLog("fetchProjects error: \(e)")
        } catch {}

        if generation == listGeneration {
            isLoading = false
            isLoadingMore = false
        }
    }

    func resetFilter() {
        filter = ProjectFilter()
    }

    func applyFilter(_ newFilter: ProjectFilter) {
        filter = newFilter
        listGeneration += 1
        isLoading = true
        self.error = nil
        Task { await fetchProjects() }
    }

    func clearFilter() {
        filter = ProjectFilter()
        listGeneration += 1
        isLoading = true
        self.error = nil
        Task { await fetchProjects() }
    }

    func setSearch(_ query: String) {
        let search: String? = query.isEmpty ? nil : query
        filter = filter.copyWith(search: .some(search))
        listGeneration += 1
        isLoading = true
        self.error = nil
        Task { await fetchProjects() }
    }

    func fetchProjectDetail(_ id: Int) async {
        currentProject = nil
        isLoadingDetail = true
        detailError = nil
        milestones.removeAll()
        members.removeAll()

        do {
            let response = try await api.get("/projects/\(id)")
            if response.statusCode == 200, let raw = response.data as? JSON {
                let data = raw["data"] as? JSON ?? raw
                let project = ProjectModel.fromJson(data)
                currentProject = project
                members.removeAll()
                members.append(contentsOf: project.members)
            }
        } catch let e as ApiException {
            detailError = L10n.projectDetailLoadFailed
            debugLog("fetchProjectDetail error: \(e)")
        } catch {}

        isLoadingDetail = false

        if currentProject != nil {
            await fetchMilestones(id)
        }
    }

    func fetchMilestones(_ projectId: Int) async {
        isLoadingMilestones = true

        do {
            let response = try await api.get("/projects/\(projectId)/milestones")
            if response.statusCode == 200 {
                let raw = response.data
                let dataList: [Any] = (raw as? JSON).map { $0["data"] as? [Any] ?? [] }
                    ?? (raw as? [Any] ?? [])
                milestones = dataList
                    .compactMap { $0 as? JSON }
                    .map { MilestoneModel.fromJson($0) }
            }
        } catch let e as ApiException {
            debugLog("fetchMilestones error: \(e)")
        } catch {}

        isLoadingMilestones = false
    }

    func fetchMembers(_ projectId: Int) async {
        isLoadingMembers = true

        do {
            let response = try await api.get("/projects/\(projectId)/members")
            if response.statusCode == 200 {
                let raw = response.data
                let dataList: [Any] = (raw as? JSON).map { $0["data"] as? [Any] ?? [] }
                    ?? (raw as? [Any] ?? [])
                members = dataList
                    .compactMap { $0 as? JSON }
                    .map { ProjectMemberModel.fromJson($0) }
            }
        } catch let e as ApiException {
            debugLog("fetchMembers error: \(e)")
        } catch {}

        isLoadingMembers = false
    }

    func fetchAvailableUsers(_ projectId: Int) async {
        isLoadingAvailable = true

        do {
            let response = try await api.get("/projects/\(projectId)/available-users")
            if response.statusCode == 200 {
                let raw = response.data
                let dataList: [Any] = (raw as? JSON).map { $0["data"] as? [Any] ?? [] }
                    ?? (raw as? [Any] ?? [])
                availableUsers = dataList
                    .compactMap { $0 as? JSON }
                    .map { ProjectMemberModel.fromJson($0) }
            }
        } catch let e as ApiException {
            debugLog("fetchAvailableUsers error: \(e)")
        } catch {}

        isLoadingAvailable = false
    }

    @discardableResult
    func createProject(_ data: [String: Any?]) async -> (Bool, Int?, String?) {
        do {
            let response = try await api.post("/projects", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let projectData = raw["data"] as? JSON ?? raw
                let id = (projectData["id"] as? NSNumber).flatMap { JsonParser.isBoolNumber($0) ? nil : JsonParser.toInt($0) }
                await fetchProjects()
                return (true, id, nil)
            }
            return (false, nil, L10n.projectCreateFailed)
        } catch let e as ApiException {
            debugLog("createProject error: \(describe(e.responseData))")
            if e.statusCode == 422, let responseData = e.responseData as? JSON {
                if let errors = responseData["errors"] as? JSON, !errors.isEmpty {
                    return (false, nil, joinErrors(errors, e))
                }
                if let msg = responseData["message"] as? String, !msg.isEmpty {
                    return (false, nil, msg)
                }
            }
            return (false, nil, L10n.projectCreateFailed)
        } catch {
            return (false, nil, L10n.projectCreateFailed)
        }
    }

    @discardableResult
    func updateProject(_ projectId: Int, _ data: [String: Any?]) async -> (Bool, String?) {
        do {
            let response = try await api.put("/projects/\(projectId)", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                await fetchProjects()
                return (true, nil)
            }
        } catch let e as ApiException {
            debugLog("updateProject error: \(describe(e.responseData))")
            if e.statusCode == 422, let responseData = e.responseData as? JSON {
                if let errors = responseData["errors"] as? JSON, !errors.isEmpty {
                    return (false, joinErrors(errors, e))
                }
                if let msg = responseData["message"] as? String, !msg.isEmpty { return (false, msg) }
            }
            return (false, L10n.projectUpdateFailed)
        } catch {}
        return (false, L10n.projectUpdateFailed)
    }

    @discardableResult
    func duplicateProject(_ id: Int, _ options: [String: Bool]) async -> (Bool, ProjectModel?, String?) {
        do {
            let response = try await api.post("/projects/\(id)/duplicate", data: options)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let projectData = raw["data"] as? JSON ?? raw
                let newProject = ProjectModel.fromJson(projectData)
                await fetchProjects()
                return (true, newProject, nil)
            }
            return (false, nil, L10n.projectDuplicateFailure)
        } catch let e as ApiException {
            debugLog("duplicateProject error: \(describe(e.responseData))")
            if let responseData = e.responseData as? JSON {
                if let msg = responseData["message"] as? String, !msg.isEmpty { return (false, nil, msg) }
            }
            return (false, nil, L10n.projectDuplicateFailure)
        } catch {
            return (false, nil, L10n.projectDuplicateFailure)
        }
    }

    @discardableResult
    func deleteProject(_ id: Int) async -> (Bool, String?) {
        do {
            let response = try await api.delete("/projects/\(id)")
            if response.statusCode == 200 || response.statusCode == 204 {
                projects.removeAll { $0.id == id }
                total = min(max(total - 1, 0), total)
                return (true, nil)
            }
            return (false, L10n.projectDeleteFailure)
        } catch let e as ApiException {
            debugLog("deleteProject error: \(describe(e.responseData))")
            if let responseData = e.responseData as? JSON {
                if let msg = responseData["message"] as? String, !msg.isEmpty { return (false, msg) }
            }
            return (false, L10n.projectDeleteFailure)
        } catch {
            return (false, L10n.projectDeleteFailure)
        }
    }

    @discardableResult
    func addMembers(_ projectId: Int, _ userIds: [Int]) async -> Bool {
        do {
            let response = try await api.post(
                "/projects/\(projectId)/members",
                data: ["members": userIds] as JSON
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                await fetchMembers(projectId)
                return true
            }
        } catch let e as ApiException {
            debugLog("addMembers error: \(e)")
        } catch {}
        return false
    }

    private func joinErrors(_ errors: JSON, _ e: ApiException) -> String {
        e.orderedEntries(errors, at: "errors").map(\.value)
            .flatMap { v -> [Any] in (v as? [Any]) ?? [v] }
            .map { JsonParser.dartString($0) }
            .joined(separator: "\n")
    }

    private func describe(_ value: Any?) -> String {
        guard let value else { return "null" }
        return JsonParser.dartString(value)
    }
}
