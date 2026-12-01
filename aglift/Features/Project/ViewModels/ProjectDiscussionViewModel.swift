import Foundation
import Observation

@Observable
final class ProjectDiscussionViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var categories: [DiscussionCategoryModel] = []
    private(set) var isLoadingCategories = false

    private(set) var discussions: [DiscussionModel] = []
    private(set) var isLoadingDiscussions = false
    private(set) var discussionError: String?

    private var replies: [Int: [DiscussionReplyModel]] = [:]
    private var loadingReplies: Set<Int> = []
    private(set) var replyError: String?

    private(set) var isBusy = false

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func repliesFor(_ discussionId: Int) -> [DiscussionReplyModel] {
        replies[discussionId] ?? []
    }

    func isLoadingReplies(_ discussionId: Int) -> Bool {
        loadingReplies.contains(discussionId)
    }

    func fetchCategories() async {
        if isLoadingCategories { return }
        isLoadingCategories = true

        do {
            let response = try await api.get("/projects/discussion-categories")
            if response.statusCode == 200, let raw = response.data as? JSON {
                let list = raw["data"] as? [Any] ?? []
                categories = list
                    .compactMap { $0 as? JSON }
                    .map { DiscussionCategoryModel.fromJson($0) }
            }
        } catch let e as ApiException {
            debugLog("fetchCategories error: \(e)")
        } catch {}

        isLoadingCategories = false
    }

    @ObservationIgnored private var discussionsProjectId: Int?

    func fetchDiscussions(_ projectId: Int) async {
        if discussionsProjectId != projectId {
            discussionsProjectId = projectId
            discussions = []
        }
        isLoadingDiscussions = true
        discussionError = nil

        do {
            let response = try await api.get("/projects/\(projectId)/discussions")
            if response.statusCode == 200, let raw = response.data as? JSON {
                let list = raw["data"] as? [Any] ?? []
                discussions = list
                    .compactMap { $0 as? JSON }
                    .map { DiscussionModel.fromJson($0) }
            }
        } catch let e as ApiException {
            discussionError = extractError(e, L10n.discussionErrorLoad)
            debugLog("fetchDiscussions error: \(e)")
        } catch {}

        isLoadingDiscussions = false
    }

    @discardableResult
    func createDiscussion(_ projectId: Int, categoryId: Int, title: String) async -> (Bool, String?) {
        isBusy = true
        defer { isBusy = false }

        do {
            let response = try await api.post(
                "/projects/\(projectId)/discussions",
                data: ["discussion_category_id": categoryId, "title": title] as JSON
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                if let data = raw["data"] as? JSON {
                    discussions.insert(DiscussionModel.fromJson(data), at: 0)
                }
                return (true, nil)
            }
            return (false, L10n.discussionErrorCreate)
        } catch let e as ApiException {
            return (false, extractError(e, L10n.discussionErrorCreate))
        } catch {
            return (false, L10n.discussionErrorCreate)
        }
    }

    @discardableResult
    func updateDiscussion(_ projectId: Int, _ discussionId: Int, categoryId: Int? = nil, title: String? = nil) async -> (Bool, String?) {
        isBusy = true
        defer { isBusy = false }

        do {
            var data: JSON = [:]
            if let categoryId { data["discussion_category_id"] = categoryId }
            if let title { data["title"] = title }
            let response = try await api.put(
                "/projects/\(projectId)/discussions/\(discussionId)",
                data: data
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                if let updated = raw["data"] as? JSON {
                    if let idx = discussions.firstIndex(where: { $0.id == discussionId }) {
                        discussions[idx] = DiscussionModel.fromJson(updated)
                    }
                }
                return (true, nil)
            }
            return (false, L10n.discussionErrorUpdate)
        } catch let e as ApiException {
            return (false, extractError(e, L10n.discussionErrorUpdate))
        } catch {
            return (false, L10n.discussionErrorUpdate)
        }
    }

    @discardableResult
    func deleteDiscussion(_ projectId: Int, _ discussionId: Int) async -> (Bool, String?) {
        isBusy = true
        defer { isBusy = false }

        do {
            let response = try await api.delete("/projects/\(projectId)/discussions/\(discussionId)")
            if response.statusCode == 200 || response.statusCode == 204 {
                discussions.removeAll { $0.id == discussionId }
                replies.removeValue(forKey: discussionId)
                return (true, nil)
            }
            return (false, L10n.discussionErrorDelete)
        } catch let e as ApiException {
            return (false, extractError(e, L10n.discussionErrorDelete))
        } catch {
            return (false, L10n.discussionErrorDelete)
        }
    }

    func fetchReplies(_ projectId: Int, _ discussionId: Int) async {
        if loadingReplies.contains(discussionId) { return }
        loadingReplies.insert(discussionId)
        replyError = nil

        do {
            let response = try await api.get("/projects/\(projectId)/discussions/\(discussionId)/replies")
            if response.statusCode == 200, let raw = response.data as? JSON {
                let list = raw["data"] as? [Any] ?? []
                replies[discussionId] = list
                    .compactMap { $0 as? JSON }
                    .map { DiscussionReplyModel.fromJson($0) }
            }
        } catch let e as ApiException {
            replyError = extractError(e, L10n.discussionErrorLoadReplies)
            debugLog("fetchReplies error: \(e)")
        } catch {}

        loadingReplies.remove(discussionId)
    }

    @discardableResult
    func createReply(_ projectId: Int, _ discussionId: Int, _ body: String) async -> (Bool, String?) {
        isBusy = true
        defer { isBusy = false }

        do {
            let response = try await api.post(
                "/projects/\(projectId)/discussions/\(discussionId)/replies",
                data: ["body": body] as JSON
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                let raw = response.json
                if let data = raw["data"] as? JSON {
                    let reply = DiscussionReplyModel.fromJson(data)
                    replies[discussionId, default: []].append(reply)
                }
                return (true, nil)
            }
            return (false, L10n.discussionErrorSendReply)
        } catch let e as ApiException {
            return (false, extractError(e, L10n.discussionErrorSendReply))
        } catch {
            return (false, L10n.discussionErrorSendReply)
        }
    }

    @discardableResult
    func updateReply(_ projectId: Int, _ discussionId: Int, _ replyId: Int, _ body: String) async -> (Bool, String?) {
        isBusy = true
        defer { isBusy = false }

        do {
            let response = try await api.put(
                "/projects/\(projectId)/discussions/\(discussionId)/replies/\(replyId)",
                data: ["body": body] as JSON
            )
            if response.statusCode == 200 || response.statusCode == 201 {
                if var list = replies[discussionId] {
                    if let idx = list.firstIndex(where: { $0.id == replyId }) {
                        list[idx] = list[idx].copyWith(body: body)
                        replies[discussionId] = list
                    }
                }
                return (true, nil)
            }
            return (false, L10n.discussionErrorUpdateReply)
        } catch let e as ApiException {
            return (false, extractError(e, L10n.discussionErrorUpdateReply))
        } catch {
            return (false, L10n.discussionErrorUpdateReply)
        }
    }

    @discardableResult
    func deleteReply(_ projectId: Int, _ discussionId: Int, _ replyId: Int) async -> (Bool, String?) {
        isBusy = true
        defer { isBusy = false }

        do {
            let response = try await api.delete(
                "/projects/\(projectId)/discussions/\(discussionId)/replies/\(replyId)"
            )
            if response.statusCode == 200 || response.statusCode == 204 {
                replies[discussionId]?.removeAll { $0.id == replyId }
                return (true, nil)
            }
            return (false, L10n.discussionErrorDeleteReply)
        } catch let e as ApiException {
            return (false, extractError(e, L10n.discussionErrorDeleteReply))
        } catch {
            return (false, L10n.discussionErrorDeleteReply)
        }
    }

    private func extractError(_ e: ApiException, _ fallback: String) -> String {
        if let data = e.responseData as? JSON {
            if let msg = data["message"] as? String, !msg.isEmpty { return msg }
            if let errors = data["errors"] as? JSON, !errors.isEmpty {
                return e.orderedEntries(errors, at: "errors").map(\.value)
                    .flatMap { v -> [Any] in (v as? [Any]) ?? [v] }
                    .map { JsonParser.dartString($0) }
                    .joined(separator: "\n")
            }
        }
        return e.message ?? fallback
    }
}
