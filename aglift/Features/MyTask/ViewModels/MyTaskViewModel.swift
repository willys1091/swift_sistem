import Foundation
import Observation

@Observable
final class MyTaskViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var userSearchResults: [TaskMemberModel] = []
    private(set) var isSearchingUsers = false

    private(set) var tasks: [TaskModel] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var error: String?
    private(set) var forbidden = false
    private var listGeneration = 0
    private var currentPage = 1
    private var lastPage = 1
    private(set) var total = 0
    private(set) var actionError: String?

    private(set) var filter = TaskFilter()

    private(set) var boardColumns: [BoardColumnModel] = []
    private(set) var boardColumnsLoaded = false

    private(set) var categories: [TaskCategoryModel] = []
    private(set) var isLoadingCategories = false
    private(set) var categoriesError: String?

    private(set) var labels: [LabelModel] = []
    private(set) var isLoadingLabels = false
    private(set) var labelsError: String?

    private(set) var currentTask: TaskModel?
    private(set) var isLoadingDetail = false
    private(set) var detailError: String?
    private var dependency: TaskModel?
    private var loadingDependencyId: Int?

    private(set) var comments: [TaskCommentModel] = []
    private(set) var isLoadingComments = false
    private(set) var isSubmittingComment = false

    private(set) var notes: [TaskNoteModel] = []
    private(set) var isLoadingNotes = false
    private(set) var isSubmittingNote = false

    private var subTaskCache: [Int: [SubTaskModel]] = [:]
    private var loadingSubTaskIds: Set<Int> = []
    private(set) var isSubmittingSubTask = false

    private(set) var incompleteCount = 0
    private(set) var completedCount = 0

    private var fileCache: [Int: [TaskFileModel]] = [:]
    private var loadingFileTaskIds: Set<Int> = []
    private var uploadingTaskFileKeys: Set<Int> = []
    private var fileErrors: [Int: String] = [:]

    private var subTaskFileCache: [String: [TaskFileModel]] = [:]
    private var loadingSubTaskFileKeys: Set<String> = []
    private var uploadingSubTaskFileKeys: Set<String> = []

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    var hasMore: Bool { currentPage < lastPage }

    func dependencyOf(_ task: TaskModel) -> TaskModel? {
        task.dependentTaskId != nil && dependency?.id == task.dependentTaskId
            ? dependency
            : nil
    }

    func isLoadingDependencyFor(_ task: TaskModel) -> Bool {
        task.dependentTaskId != nil && loadingDependencyId == task.dependentTaskId
    }

    func taskFor(_ taskId: Int) -> TaskModel? {
        currentTask?.id == taskId
            ? currentTask
            : tasks.first { $0.id == taskId }
    }

    func isTaskLocked(_ taskId: Int) -> Bool {
        let task = currentTask?.id == taskId
            ? currentTask
            : tasks.first { $0.id == taskId }
        return task?.isContentLocked ?? false
    }

    func subTasksFor(_ taskId: Int) -> [SubTaskModel] { subTaskCache[taskId] ?? [] }
    func isLoadingSubTasksFor(_ taskId: Int) -> Bool { loadingSubTaskIds.contains(taskId) }
    func hasLoadedSubTasksFor(_ taskId: Int) -> Bool { subTaskCache[taskId] != nil }

    private func updateCounts() {
        incompleteCount = tasks.filter { !$0.isCompleted }.count
        completedCount = tasks.filter { $0.isCompleted }.count
    }

    func fetchBoardColumns(force: Bool = false) async {
        if !force && boardColumnsLoaded { return }
        do {
            let response = try await api.get("/tasks/board-columns")
            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                boardColumns = dataList.compactMap { $0 as? JSON }.map { BoardColumnModel.fromJson($0) }
                boardColumnsLoaded = true
            }
        } catch {
            debugLog("fetchBoardColumns error: \(describe(dioException(error)))")
        }
    }

    func fetchCategories(force: Bool = false) async {
        if !force && !categories.isEmpty { return }
        isLoadingCategories = true
        categoriesError = nil
        do {
            let response = try await api.get("/tasks/categories")
            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                categories = dataList.compactMap { $0 as? JSON }.map { TaskCategoryModel.fromJson($0) }
            }
        } catch {
            let e = dioException(error)
            categoriesError = serverMessage(e) ?? L10n.taskCategoriesFailed
            debugLog("MyTask fetchCategories error: \(describe(e))")
        }
        isLoadingCategories = false
    }

    func fetchLabels(force: Bool = false) async {
        if !force && !labels.isEmpty { return }
        isLoadingLabels = true
        labelsError = nil
        do {
            let response = try await api.get("/labels")
            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                labels = dataList.compactMap { $0 as? JSON }.map { LabelModel.fromJson($0) }
            }
        } catch {
            let e = dioException(error)
            labelsError = serverMessage(e) ?? L10n.labelLoadFailed
            debugLog("MyTask fetchLabels error: \(describe(e))")
        }
        isLoadingLabels = false
    }

    @discardableResult
    func syncTaskLabels(_ taskId: Int, _ labelIds: [Int]) async -> Bool {
        actionError = nil
        do {
            let response = try await api.put("/tasks/\(taskId)/labels", data: ["label_ids": labelIds])
            return response.statusCode == 200
        } catch {
            let e = dioException(error)
            debugLog("MyTask syncTaskLabels error: \(describe(e))")
            actionError = serverMessage(e)
            return false
        }
    }

    func fetchTasks(refresh: Bool = true, silent: Bool = false) async {
        if silent && refresh {
            if isLoading { return }
            if !tasks.isEmpty {
                await reloadLoadedTasks()
                return
            }
        }
        if refresh {
            listGeneration += 1
            currentPage = 1
            tasks.removeAll()
            isLoading = true
            self.error = nil
            Task { await fetchBoardColumns(force: true) }
        } else {
            if !hasMore || isLoadingMore { return }
            isLoadingMore = true
        }
        let generation = listGeneration

        do {
            var params: QueryParams = [
                "page": refresh ? 1 : currentPage + 1,
                "per_page": 15,
            ]
            params.addAll(filter.toQueryParams())

            let response = try await api.get("/tasks", queryParameters: params)
            if generation != listGeneration { return }

            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                let meta = JsonParser.pageMeta(raw)

                let newTasks = dataList.compactMap { $0 as? JSON }.map { TaskModel.fromJson($0) }

                if refresh {
                    tasks.removeAll()
                    currentPage = 1
                } else {
                    currentPage = currentPage + 1
                }

                tasks.append(contentsOf: newTasks)
                lastPage = JsonParser.toInt(meta["last_page"]) ?? 1
                total = JsonParser.toInt(meta["total"]) ?? tasks.count

                collectBoardColumns(newTasks)
                updateCounts()
                forbidden = false
            }
        } catch {
            if generation != listGeneration { return }
            let e = dioException(error)
            forbidden = e.statusCode == 403
            self.error = serverMessage(e) ?? L10n.taskLoadFailed
            debugLog("MyTask fetchTasks error: \(describe(e))")
        }
        if generation == listGeneration {
            isLoading = false
            isLoadingMore = false
        }
    }

    private func reloadLoadedTasks() async {
        listGeneration += 1
        let generation = listGeneration
        isLoadingMore = false
        let perPage = min(max(((tasks.count + 14) / 15) * 15, 15), 105)

        do {
            var params: QueryParams = [
                "page": 1,
                "per_page": perPage,
            ]
            params.addAll(filter.toQueryParams())

            let response = try await api.get("/tasks", queryParameters: params)
            if generation != listGeneration { return }

            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                let meta = JsonParser.pageMeta(raw)

                let newTasks = dataList.compactMap { $0 as? JSON }.map { TaskModel.fromJson($0) }

                tasks = newTasks
                total = JsonParser.toInt(meta["total"]) ?? tasks.count
                currentPage = perPage / 15
                lastPage = total > 0 ? Int((Double(total) / 15).rounded(.up)) : 1
                collectBoardColumns(newTasks)
                updateCounts()
                forbidden = false
                self.error = nil
            }
        } catch {
            debugLog("MyTask silent reload error: \(describe(dioException(error)))")
        }
    }

    private func collectBoardColumns(_ tasks: [TaskModel]) {
        for task in tasks {
            if let columnId = task.boardColumnId,
               let columnName = task.boardColumnName,
               let columnSlug = task.boardColumnSlug {
                let exists = boardColumns.contains { $0.id == columnId }
                if !exists {
                    boardColumns.append(BoardColumnModel(id: columnId, name: columnName, slug: columnSlug))
                }
            }
        }
    }

    func applyFilter(_ newFilter: TaskFilter) async {
        filter = newFilter
        await fetchTasks()
    }

    func clearFilter() async {
        filter = TaskFilter()
        await fetchTasks()
    }

    func fetchTaskDetail(_ taskId: Int) async {
        if currentTask?.id != taskId {
            currentTask = nil
            comments.removeAll()
            notes.removeAll()
            dependency = nil
        }
        isLoadingDetail = true
        detailError = nil

        var loaded = false
        do {
            let response = try await api.get("/tasks/\(taskId)")
            if response.statusCode == 200 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                let task = TaskModel.fromJson(data)
                currentTask = task
                collectBoardColumns([task])
                loaded = true
            }
        } catch {
            let e = dioException(error)
            detailError = serverMessage(e) ?? L10n.taskDetailLoadFailed
            debugLog("MyTask fetchDetail error: \(describe(e))")
        }
        isLoadingDetail = false

        if loaded, let task = currentTask {
            async let commentsDone: Void = fetchComments(taskId)
            async let notesDone: Void = fetchNotes(taskId)
            async let subTasksDone: Void = fetchSubTasks(taskId, force: true)
            async let filesDone: Void = fetchTaskFiles(taskId)
            async let dependencyDone: Void = fetchDependency(task)
            _ = await (commentsDone, notesDone, subTasksDone, filesDone, dependencyDone)
        }
    }

    private func fetchDependency(_ task: TaskModel) async {
        guard let dependencyId = task.dependentTaskId else {
            dependency = nil
            return
        }
        loadingDependencyId = dependencyId
        var loaded: TaskModel?
        do {
            let response = try await api.get("/tasks/\(dependencyId)")
            if response.statusCode == 200 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                loaded = TaskModel.fromJson(data)
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask fetchDependency(\(dependencyId)) error: \(describe(e))")
        }
        if loadingDependencyId == dependencyId { loadingDependencyId = nil }
        if currentTask?.id == task.id { dependency = loaded }
    }

    func refreshCompletionRequirements(_ task: TaskModel) async {
        async let filesDone: Void = fetchTaskFiles(task.id)
        async let subTasksDone: Void = fetchSubTasks(task.id, force: true)
        async let dependencyDone: Void = fetchDependency(task)
        _ = await (filesDone, subTasksDone, dependencyDone)
    }

    @discardableResult
    func updateTaskStatus(_ taskId: Int, _ boardColumnId: Int) async -> (Bool, String?) {
        do {
            let response = try await api.post("/tasks/\(taskId)/change-status", data: ["board_column_id": boardColumnId])
            if response.statusCode == 200 {
                let raw = response.json
                let data = raw["data"] as? JSON ?? raw
                let updated = TaskModel.fromJson(data)

                if let idx = tasks.firstIndex(where: { $0.id == taskId }) { tasks[idx] = updated }

                if currentTask?.id == taskId { currentTask = updated }

                updateCounts()
                return (true, nil)
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask updateStatus error: \(describe(e))")
            let errMsg = e.responseMap.map { extractErrorMessage($0, e) }
            return (false, errMsg)
        }
        return (false, nil)
    }

    @discardableResult
    func createTask(_ data: [String: Any?]) async -> (Bool, TaskModel?, String?) {
        do {
            let response = try await api.post("/tasks", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let taskData = raw["data"] as? JSON ?? raw
                let created = taskData["id"] != nil ? TaskModel.fromJson(taskData) : nil
                await fetchTasks()
                return (true, created, nil)
            }
        } catch {
            let e = dioException(error)
            let msg = e.responseMap.map { extractErrorMessage($0, e) } ?? L10n.taskCreateFailed
            return (false, nil, msg)
        }
        return (false, nil, L10n.taskCreateFailed)
    }

    @discardableResult
    func updateTask(_ taskId: Int, _ data: [String: Any?]) async -> (Bool, String?) {
        do {
            let response = try await api.put("/tasks/\(taskId)", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                return (true, nil)
            }
        } catch {
            let e = dioException(error)
            debugLog("updateTask error: \(dartString(e.responseData))")
            let msg = e.responseMap.map { extractErrorMessage($0, e) } ?? L10n.taskUpdateFailed
            return (false, msg)
        }
        return (false, L10n.taskUpdateFailed)
    }

    func fetchAvailableUsers(_ taskId: Int) async {
        isSearchingUsers = true
        userSearchResults = []
        do {
            let response = try await api.get("/tasks/\(taskId)/available-users")
            if response.statusCode == 200 {
                let dataList = dataListOf(response.data)
                userSearchResults = dataList.compactMap { $0 as? JSON }.map { TaskMemberModel.fromJson($0) }
                debugLog("fetchAvailableUsers: \(userSearchResults.count) users")
            }
        } catch {
            let e = dioException(error)
            debugLog("fetchAvailableUsers error: \(dartString(e.statusCode)) \(dartString(e.message))")
        }
        isSearchingUsers = false
    }

    func fetchEditTaskUsers(_ taskId: Int, projectId: Int? = nil) async {
        isSearchingUsers = true
        userSearchResults = []
        do {
            let endpoint = projectId != nil
                ? "/projects/\(projectId!)/members"
                : "/tasks/\(taskId)/available-users"
            let response = try await api.get(endpoint)
            if response.statusCode == 200 {
                let dataList = dataListOf(response.data)
                userSearchResults = dataList.compactMap { $0 as? JSON }.map { map -> TaskMemberModel in
                    if projectId != nil {
                        let user = map["user"] as? JSON ?? map
                        return TaskMemberModel(
                            id: JsonParser.toInt(user["id"]) ?? 0,
                            name: JsonParser.toStr(user["name"]) ?? "",
                            email: JsonParser.toStr(user["email"]),
                            avatar: JsonParser.toStr(user["image"] ?? user["avatar"])
                        )
                    }
                    return TaskMemberModel.fromJson(map)
                }
                debugLog("fetchEditTaskUsers (projectId=\(dartString(projectId))): \(userSearchResults.count) users")
            }
        } catch {
            let e = dioException(error)
            debugLog("fetchEditTaskUsers error: \(dartString(e.statusCode)) \(dartString(e.message))")
        }
        isSearchingUsers = false
    }

    func clearUserSearch() {
        userSearchResults = []
    }

    @discardableResult
    func addTaskMembers(_ taskId: Int, _ userIds: [Int]) async -> Bool {
        if userIds.isEmpty { return false }
        actionError = nil
        do {
            let response = try await api.post("/tasks/\(taskId)/members", data: ["user_ids": userIds])
            return response.statusCode == 200 || response.statusCode == 201
        } catch {
            let e = dioException(error)
            debugLog("addTaskMembers error: \(dartString(e.message))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func removeTaskMember(_ taskId: Int, _ userId: Int) async -> Bool {
        actionError = nil
        do {
            let response = try await api.delete("/tasks/\(taskId)/members/\(userId)")
            return response.statusCode == 200 || response.statusCode == 204
        } catch {
            let e = dioException(error)
            debugLog("removeTaskMember error: \(dartString(e.message))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func deleteTask(_ taskId: Int) async -> Bool {
        actionError = nil
        do {
            let response = try await api.delete("/tasks/\(taskId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                let before = tasks.count
                tasks.removeAll { $0.id == taskId }
                if tasks.count < before && total > 0 { total -= 1 }
                updateCounts()
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("deleteTask error: \(dartString(e.message))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func duplicateTask(_ taskId: Int) async -> Bool {
        actionError = nil
        do {
            let response = try await api.post("/tasks/\(taskId)/duplicate")
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let taskData = raw["data"] as? JSON ?? raw
                let newTaskId = JsonParser.toInt(taskData["id"])
                let copiedMemberIds = Set((taskData["users"] as? [Any] ?? []).compactMap { ($0 as? JSON).flatMap { JsonParser.toInt($0["id"]) } })

                if let newTaskId {
                    let original = tasks.first { $0.id == taskId }
                    if let original, !original.labels.isEmpty {
                        await syncTaskLabels(newTaskId, original.labels.map { $0.id })
                    }

                    if let entityData = storage.getSelectedEntity() {
                        let entity = EntityModel.fromStorage(entityData)
                        if !copiedMemberIds.contains(entity.id) {
                            await addTaskMembers(newTaskId, [entity.id])
                        }
                    }
                }

                filter = filter.copyWith(boardColumnSlug: .some(nil))
                await fetchTasks(refresh: true)
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("duplicateTask error: \(dartString(e.message))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func addTaskNote(_ taskId: Int, _ note: String) async -> Bool {
        if isSubmittingNote { return false }
        actionError = nil
        isSubmittingNote = true
        defer { isSubmittingNote = false }
        do {
            let response = try await api.post("/tasks/\(taskId)/notes", data: ["note": note])
            if response.statusCode == 200 || response.statusCode == 201 {
                await fetchNotes(taskId)
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("addTaskNote error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    func fetchNotes(_ taskId: Int) async {
        isLoadingNotes = true

        do {
            let response = try await api.get("/tasks/\(taskId)/notes")
            if response.statusCode == 200 {
                let dataList = dataListOf(response.data)
                notes = dataList.compactMap { $0 as? JSON }.map { TaskNoteModel.fromJson($0) }
            }
        } catch {
            debugLog("fetchNotes error: \(describe(dioException(error)))")
        }
        isLoadingNotes = false
    }

    func fetchComments(_ taskId: Int) async {
        isLoadingComments = true

        do {
            let response = try await api.get("/tasks/\(taskId)/comments")
            if response.statusCode == 200 {
                let raw = response.json
                let dataList = raw["data"] as? [Any] ?? []
                comments = dataList.compactMap { $0 as? JSON }.map { TaskCommentModel.fromJson($0) }
            }
        } catch {
            debugLog("MyTask fetchComments error: \(describe(dioException(error)))")
        }
        isLoadingComments = false
    }

    @discardableResult
    func addComment(_ taskId: Int, _ comment: String) async -> Bool {
        actionError = nil
        isSubmittingComment = true
        defer { isSubmittingComment = false }

        do {
            let response = try await api.post("/tasks/\(taskId)/comments", data: ["comment": comment])
            if response.statusCode == 200 || response.statusCode == 201 {
                await fetchComments(taskId)
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask addComment error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func deleteComment(_ taskId: Int, _ commentId: Int) async -> Bool {
        actionError = nil
        do {
            let response = try await api.delete("/tasks/\(taskId)/comments/\(commentId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                comments.removeAll { $0.id == commentId }
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask deleteComment error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func updateComment(_ taskId: Int, _ commentId: Int, _ text: String) async -> Bool {
        actionError = nil
        do {
            let response = try await api.put("/tasks/\(taskId)/comments/\(commentId)", data: ["comment": text])
            if response.statusCode == 200 {
                let json = (response.data as? JSON)?["data"] as? JSON
                if let idx = comments.firstIndex(where: { $0.id == commentId }) {
                    let old = comments[idx]
                    comments[idx] = json != nil
                        ? TaskCommentModel.fromJson(json!)
                        : TaskCommentModel(
                            id: commentId,
                            comment: text,
                            userId: old.userId,
                            userName: old.userName,
                            userAvatar: old.userAvatar,
                            createdAt: old.createdAt
                        )
                }
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask updateComment error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    func fetchCommentReactions(_ taskId: Int, _ commentId: Int) async -> [String: [String]]? {
        do {
            let response = try await api.get("/tasks/\(taskId)/comments/\(commentId)/reactions")
            if response.statusCode == 200 {
                let raw = (response.data as? JSON)?["data"] as? JSON ?? [:]

                func parseNames(_ key: String) -> [String] {
                    (raw[key] as? [Any] ?? [])
                        .compactMap { $0 as? JSON }
                        .map { JsonParser.toStr($0["name"]) ?? "" }
                        .filter { !$0.isEmpty }
                }

                return [
                    "likeUsers": parseNames("like_users"),
                    "dislikeUsers": parseNames("dislike_users"),
                ]
            }
        } catch {
            debugLog("MyTask fetchCommentReactions error: \(describe(dioException(error)))")
        }
        return nil
    }

    @discardableResult
    func reactToComment(_ taskId: Int, _ commentId: Int, _ emojiName: String) async -> Bool {
        actionError = nil
        do {
            let response = try await api.post("/tasks/\(taskId)/comments/\(commentId)/react", data: ["emoji_name": emojiName])
            if response.statusCode == 200 {
                let json = (response.data as? JSON)?["data"] as? JSON
                if let json {
                    if let idx = comments.firstIndex(where: { $0.id == commentId }) {
                        comments[idx] = TaskCommentModel.fromJson(json)
                    }
                }
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask reactToComment error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func deleteNote(_ taskId: Int, _ noteId: Int) async -> Bool {
        actionError = nil
        do {
            let response = try await api.delete("/tasks/\(taskId)/notes/\(noteId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                notes.removeAll { $0.id == noteId }
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask deleteNote error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func updateNote(_ taskId: Int, _ noteId: Int, _ text: String) async -> Bool {
        actionError = nil
        do {
            let response = try await api.put("/tasks/\(taskId)/notes/\(noteId)", data: ["note": text])
            if response.statusCode == 200 {
                let json = (response.data as? JSON)?["data"] as? JSON
                if let idx = notes.firstIndex(where: { $0.id == noteId }) {
                    let old = notes[idx]
                    notes[idx] = json != nil
                        ? TaskNoteModel.fromJson(json!)
                        : TaskNoteModel(
                            id: noteId,
                            note: text,
                            userId: old.userId,
                            userName: old.userName,
                            createdAt: old.createdAt
                        )
                }
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("MyTask updateNote error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    func fetchSubTasks(_ taskId: Int, force: Bool = false) async {
        if !force && hasLoadedSubTasksFor(taskId) { return }
        if loadingSubTaskIds.contains(taskId) { return }

        loadingSubTaskIds.insert(taskId)

        do {
            let response = try await api.get("/tasks/\(taskId)/sub-tasks")
            if response.statusCode == 200 {
                let dataList = dataListOf(response.data)
                subTaskCache[taskId] = dataList.compactMap { $0 as? JSON }.map { SubTaskModel.fromJson($0) }
            }
        } catch {
            debugLog("fetchSubTasks(\(taskId)) error: \(describe(dioException(error)))")
        }
        loadingSubTaskIds.remove(taskId)
    }

    func fetchSubTaskAvailableUsers(_ taskId: Int) async -> [TaskMemberModel] {
        do {
            let response = try await api.get("/tasks/\(taskId)/sub-tasks/available-users")
            if response.statusCode == 200 {
                let dataList = dataListOf(response.data)
                return dataList.compactMap { $0 as? JSON }.map { TaskMemberModel.fromJson($0) }
            }
        } catch {
            debugLog("fetchSubTaskAvailableUsers error: \(describe(dioException(error)))")
        }
        return []
    }

    @discardableResult
    func createSubTask(
        _ taskId: Int,
        title: String,
        description: String? = nil,
        startDate: String? = nil,
        dueDate: String? = nil,
        reffId: Int? = nil,
        assignedTo: [Int]? = nil
    ) async -> Int? {
        actionError = nil
        isSubmittingSubTask = true
        defer { isSubmittingSubTask = false }

        do {
            var body: [String: Any] = ["title": title]
            if let description, !description.isEmpty { body["description"] = description }
            if let startDate { body["start_date"] = startDate }
            if let dueDate { body["due_date"] = dueDate }
            if let reffId { body["reff_id"] = reffId }
            if let assignedTo, !assignedTo.isEmpty { body["assigned_to"] = assignedTo }

            let response = try await api.post("/tasks/\(taskId)/sub-tasks", data: body)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.data as? JSON
                let newId = JsonParser.toInt((raw?["data"] as? JSON)?["id"])
                await fetchSubTasks(taskId, force: true)
                return newId
            }
        } catch {
            let e = dioException(error)
            debugLog("createSubTask error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return nil
    }

    @discardableResult
    func toggleSubTask(_ taskId: Int, _ subTaskId: Int, _ currentlyComplete: Bool) async -> Bool {
        actionError = nil

        let completing = !currentlyComplete
        let newStatus = completing ? "complete" : "incomplete"
        let now = DateTime.now()

        var original: SubTaskModel?
        if let list = subTaskCache[taskId] {
            if let idx = list.firstIndex(where: { $0.id == subTaskId }) {
                original = list[idx]
                var updated = list
                updated[idx] = list[idx].copyWith(
                    status: newStatus,
                    completedOn: .some(completing ? now : nil)
                )
                subTaskCache[taskId] = updated
            }
        }

        do {
            let body: [String: Any?] = [
                "status": newStatus,
                "completed_on": completing ? now.toIso8601String() : nil,
            ]
            let response = try await api.put("/tasks/\(taskId)/sub-tasks/\(subTaskId)", data: body)
            if response.statusCode == 200 || response.statusCode == 201 {
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("toggleSubTask error: \(describe(e))")
            actionError = serverMessage(e)
            if let original {
                if let rollbackList = subTaskCache[taskId] {
                    if let idx = rollbackList.firstIndex(where: { $0.id == subTaskId }) {
                        var restored = rollbackList
                        restored[idx] = original
                        subTaskCache[taskId] = restored
                    }
                }
            }
        }
        return false
    }

    @discardableResult
    func updateSubTask(_ taskId: Int, _ subTaskId: Int, _ data: [String: Any?]) async -> Bool {
        actionError = nil
        isSubmittingSubTask = true
        defer { isSubmittingSubTask = false }

        do {
            let response = try await api.put("/tasks/\(taskId)/sub-tasks/\(subTaskId)", data: data)
            if response.statusCode == 200 || response.statusCode == 201 {
                await fetchSubTasks(taskId, force: true)
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("updateSubTask error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func deleteSubTask(_ taskId: Int, _ subTaskId: Int) async -> Bool {
        actionError = nil
        do {
            let response = try await api.delete("/tasks/\(taskId)/sub-tasks/\(subTaskId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                if let list = subTaskCache[taskId] {
                    subTaskCache[taskId] = list.filter { $0.id != subTaskId }
                }
                return true
            }
        } catch {
            let e = dioException(error)
            debugLog("deleteSubTask error: \(describe(e))")
            actionError = serverMessage(e)
        }
        return false
    }

    @discardableResult
    func moveSubTask(_ taskId: Int, _ subTaskId: Int, _ toIndex: Int) async -> Bool {
        guard let before = subTaskCache[taskId] else { return false }
        guard let move = SubTaskOrder.move(before, subTaskId, toIndex) else { return true }
        subTaskCache[taskId] = move.subTasks
        return await reorderSubTasks(taskId, move.items, previous: before)
    }

    @discardableResult
    func reorderSubTasks(_ taskId: Int, _ items: [[String: Any?]], previous: [SubTaskModel]? = nil) async -> Bool {
        actionError = nil
        let prev = previous ?? subTaskCache[taskId] ?? []
        do {
            _ = try await api.post("/tasks/\(taskId)/sub-tasks/reorder", data: ["items": items])
            return true
        } catch {
            let e = dioException(error)
            debugLog("reorderSubTasks error: \(describe(e))")
            actionError = serverMessage(e)
            subTaskCache[taskId] = prev
            return false
        }
    }

    func filesFor(_ taskId: Int) -> [TaskFileModel] { fileCache[taskId] ?? [] }
    func hasLoadedFilesFor(_ taskId: Int) -> Bool { fileCache[taskId] != nil }
    func isLoadingFilesFor(_ taskId: Int) -> Bool { loadingFileTaskIds.contains(taskId) }
    func fileErrorFor(_ taskId: Int) -> String? { fileErrors[taskId] }
    func isUploadingFilesFor(_ taskId: Int) -> Bool { uploadingTaskFileKeys.contains(taskId) }

    func subTaskFilesFor(_ taskId: Int, _ subTaskId: Int) -> [TaskFileModel] {
        subTaskFileCache["\(taskId)-\(subTaskId)"] ?? []
    }

    func isLoadingSubTaskFilesFor(_ taskId: Int, _ subTaskId: Int) -> Bool {
        loadingSubTaskFileKeys.contains("\(taskId)-\(subTaskId)")
    }

    func isSubTaskFilesFetched(_ taskId: Int, _ subTaskId: Int) -> Bool {
        subTaskFileCache["\(taskId)-\(subTaskId)"] != nil
    }

    func subTaskFileCountFor(_ taskId: Int, _ subTaskId: Int) -> Int {
        subTaskFileCache["\(taskId)-\(subTaskId)"]?.count ?? 0
    }

    func isUploadingSubTaskFilesFor(_ taskId: Int, _ subTaskId: Int) -> Bool {
        uploadingSubTaskFileKeys.contains("\(taskId)-\(subTaskId)")
    }

    func fetchTaskFiles(_ taskId: Int) async {
        if loadingFileTaskIds.contains(taskId) { return }
        loadingFileTaskIds.insert(taskId)
        fileErrors.removeValue(forKey: taskId)

        do {
            let response = try await api.get("/tasks/\(taskId)/files")
            if response.statusCode == 200 {
                let raw = response.json
                let list = raw["data"] as? [Any] ?? []
                let apiBase = URLComponents(string: api.baseUrl)
                fileCache[taskId] = list
                    .compactMap { $0 as? JSON }
                    .map { TaskFileModel.fromJson(normalizeFileUrl($0, apiBase)) }
            }
        } catch {
            let e = dioException(error)
            fileErrors[taskId] = serverMessage(e) ?? L10n.filesLoadFailed
            debugLog("fetchTaskFiles error: \(describe(e))")
        }
        loadingFileTaskIds.remove(taskId)
    }

    func fetchSubTaskFiles(_ taskId: Int, _ subTaskId: Int) async {
        let key = "\(taskId)-\(subTaskId)"
        if loadingSubTaskFileKeys.contains(key) { return }
        loadingSubTaskFileKeys.insert(key)
        do {
            let response = try await api.get("/tasks/\(taskId)/sub-tasks/\(subTaskId)/files")
            if response.statusCode == 200 {
                let raw = response.json
                let list = raw["data"] as? [Any] ?? []
                let apiBase = URLComponents(string: api.baseUrl)
                subTaskFileCache[key] = list
                    .compactMap { $0 as? JSON }
                    .map { TaskFileModel.fromJson(normalizeFileUrl($0, apiBase)) }
            }
        } catch {
            debugLog("fetchSubTaskFiles error: \(describe(dioException(error)))")
        }
        loadingSubTaskFileKeys.remove(key)
    }

    @discardableResult
    func deleteSubTaskFile(_ taskId: Int, _ subTaskId: Int, _ fileId: Int) async -> (Bool, String?) {
        do {
            let response = try await api.delete("/tasks/\(taskId)/sub-tasks/\(subTaskId)/files/\(fileId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                subTaskFileCache["\(taskId)-\(subTaskId)"]?.removeAll { $0.id == fileId }
                return (true, nil)
            }
            return (false, L10n.filesErrorDelete)
        } catch {
            let e = dioException(error)
            debugLog("deleteSubTaskFile error: \(describe(e))")
            if let msg = e.responseMap?["message"] as? String, !msg.isEmpty { return (false, msg) }
            return (false, L10n.filesErrorDelete)
        }
    }

    @discardableResult
    func uploadSubTaskFiles(
        _ taskId: Int,
        _ subTaskId: Int,
        _ files: [(path: String, name: String)],
        description: String? = nil
    ) async -> (Int, Int, String?) {
        let key = "\(taskId)-\(subTaskId)"
        uploadingSubTaskFileKeys.insert(key)
        do {
            var formData = FormData()
            for f in files {
                formData.files.append(("files[]", try MultipartFile.fromFile(f.path, filename: f.name)))
            }
            if let description, !description.isEmpty {
                formData.fields.append(("description", description))
            }
            let response = try await api.upload("/tasks/\(taskId)/sub-tasks/\(subTaskId)/files", formData: formData)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let results = raw["data"] as? [Any] ?? []
                var queued = 0
                for r in results {
                    guard let r = r as? JSON else { continue }
                    if let fileMap = r["file"] as? JSON {
                        let file = TaskFileModel.fromJson(fileMap)
                        subTaskFileCache[key, default: []].insert(file, at: 0)
                        queued += 1
                    }
                }
                uploadingSubTaskFileKeys.remove(key)
                return (queued, results.count, nil)
            }
            uploadingSubTaskFileKeys.remove(key)
            return (0, files.count, L10n.filesUploadFailed)
        } catch {
            let e = dioException(error)
            debugLog("uploadSubTaskFiles error: \(describe(e))")
            uploadingSubTaskFileKeys.remove(key)
            if let msg = e.responseMap?["message"] as? String, !msg.isEmpty { return (0, files.count, msg) }
            return (0, files.count, L10n.filesUploadFailed)
        }
    }

    func downloadFile(_ url: String, _ filename: String) async -> String? {
        do {
            let dir = PathProvider.getTemporaryDirectory()
            let path = "\(dir.path)/\(filename)"
            try await api.download(api.resolve(url), savePath: URL(fileURLWithPath: path))
            return path
        } catch {
            debugLog("downloadFile error: \(error)")
            return nil
        }
    }

    @discardableResult
    func deleteTaskFile(_ taskId: Int, _ fileId: Int) async -> (Bool, String?) {
        do {
            let response = try await api.delete("/tasks/\(taskId)/files/\(fileId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                fileCache[taskId]?.removeAll { $0.id == fileId }
                return (true, nil)
            }
            return (false, L10n.filesErrorDelete)
        } catch {
            let e = dioException(error)
            debugLog("deleteTaskFile error: \(describe(e))")
            if let msg = e.responseMap?["message"] as? String, !msg.isEmpty { return (false, msg) }
            return (false, L10n.filesErrorDelete)
        }
    }

    @discardableResult
    func uploadTaskFiles(_ taskId: Int, _ files: [(path: String, name: String)]) async -> (Int, Int, String?) {
        uploadingTaskFileKeys.insert(taskId)
        do {
            var formData = FormData()
            for f in files {
                formData.files.append(("files[]", try MultipartFile.fromFile(f.path, filename: f.name)))
            }
            let response = try await api.upload("/tasks/\(taskId)/files", formData: formData)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                let results = raw["data"] as? [Any] ?? []
                var queued = 0
                for r in results {
                    guard let r = r as? JSON else { continue }
                    if let fileMap = r["file"] as? JSON {
                        let file = TaskFileModel.fromJson(fileMap)
                        fileCache[taskId, default: []].insert(file, at: 0)
                        queued += 1
                    }
                }
                uploadingTaskFileKeys.remove(taskId)
                return (queued, results.count, nil)
            }
            uploadingTaskFileKeys.remove(taskId)
            return (0, files.count, L10n.filesUploadFailed)
        } catch {
            let e = dioException(error)
            debugLog("uploadTaskFiles error: \(describe(e))")
            uploadingTaskFileKeys.remove(taskId)
            if let msg = e.responseMap?["message"] as? String, !msg.isEmpty { return (0, files.count, msg) }
            return (0, files.count, L10n.filesUploadFailed)
        }
    }

    @discardableResult
    func addExternalLink(
        _ taskId: Int,
        url: String,
        name: String,
        description: String? = nil
    ) async -> (Bool, String?) {
        do {
            var body: [String: Any] = [
                "filename": name,
                "external_link": url,
                "external_link_name": name,
            ]
            if let description, !description.isEmpty { body["description"] = description }
            let response = try await api.post("/tasks/\(taskId)/files", data: body)
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                if let data = raw["data"] as? JSON {
                    let file = TaskFileModel.fromJson(data)
                    fileCache[taskId, default: []].insert(file, at: 0)
                }
                return (true, nil)
            }
            return (false, L10n.filesErrorAddLink)
        } catch {
            let e = dioException(error)
            debugLog("addExternalLink error: \(describe(e))")
            if let msg = e.responseMap?["message"] as? String, !msg.isEmpty { return (false, msg) }
            return (false, L10n.filesErrorAddLink)
        }
    }

    private func serverMessage(_ e: ApiException) -> String? {
        guard let data = e.responseMap else { return nil }
        if let message = data["message"] as? String, !message.isEmpty { return message }
        if let errors = data["errors"] as? JSON, !errors.isEmpty,
           let first = e.orderedEntries(errors, at: "errors").first?.value {
            if let list = first as? [Any], let firstMessage = list.first { return JsonParser.dartString(firstMessage) }
            if let text = first as? String, !text.isEmpty { return text }
        }
        return nil
    }

    private func extractErrorMessage(_ data: JSON, _ e: ApiException) -> String {
        if let message = data["message"] { return JsonParser.dartString(message) }
        if let errors = data["errors"] as? JSON, let first = e.orderedEntries(errors, at: "errors").first?.value {
            if let list = first as? [Any], let firstMessage = list.first { return JsonParser.dartString(firstMessage) }
        }
        return L10n.generalError
    }

    private func dataListOf(_ raw: Any?) -> [Any] {
        if let map = raw as? JSON { return map["data"] as? [Any] ?? [] }
        if let list = raw as? [Any] { return list }
        return []
    }

    private func normalizeFileUrl(_ e: JSON, _ apiBase: URLComponents?) -> JSON {
        var map = e
        guard let rawUrl = map["file_url"] as? String, let apiBase, var uri = URLComponents(string: rawUrl) else {
            return map
        }
        uri.scheme = apiBase.scheme
        uri.host = apiBase.host
        uri.port = apiBase.port == defaultPort(apiBase.scheme) ? nil : apiBase.port
        if uri.host != nil && !uri.path.isEmpty && !uri.path.hasPrefix("/") {
            uri.path = "/" + uri.path
        }
        if let normalized = uri.string { map["file_url"] = normalized }
        return map
    }

    private func defaultPort(_ scheme: String?) -> Int? {
        switch scheme?.lowercased() {
        case "http", "ws": return 80
        case "https", "wss": return 443
        default: return nil
        }
    }

    private func dioException(_ error: Error) -> ApiException {
        error as? ApiException ?? ApiException(type: .unknown, statusCode: nil, responseData: nil, message: nil)
    }

    private func describe(_ e: ApiException) -> String {
        let type: String
        switch e.type {
        case .connectionTimeout: type = "connection timeout"
        case .sendTimeout: type = "send timeout"
        case .receiveTimeout: type = "receive timeout"
        case .badCertificate: type = "bad certificate"
        case .badResponse: type = "bad response"
        case .cancel: type = "request cancelled"
        case .connectionError: type = "connection error"
        case .unknown: type = "unknown"
        }
        return "DioException [\(type)]: \(dartString(e.message))"
    }

    private func dartString(_ value: Any?) -> String {
        guard let value else { return "null" }
        let normalized = JsonBody.normalize(value)
        if normalized is NSNull { return "null" }
        return JsonParser.dartString(normalized)
    }
}
