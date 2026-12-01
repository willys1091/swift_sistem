import Foundation
import Observation

@Observable
final class PermissionViewModel {
    private let api: ApiService
    private let storage: StorageService

    private var permissions: [String: PermissionModel] = [:]
    private(set) var isLoading = false
    private(set) var isInitialized = false
    private(set) var errorMessage: String?
    private(set) var lastFetchedAt: DateTime?

    @ObservationIgnored private var currentFetchUserId: Int?

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func can(_ name: String) -> Bool {
        if !isInitialized { return false }
        guard let perm = permissions[name] else { return false }
        return perm.type.hasAccess
    }

    func canWith(_ name: String, _ requiredType: PermissionType) -> Bool {
        if !isInitialized { return false }
        guard let perm = permissions[name], perm.type.hasAccess else { return false }
        switch requiredType {
        case .all: return perm.type.canSeeAll
        case .owned: return perm.type.canSeeOwned
        case .added: return perm.type.canSeeAdded
        case .both: return perm.type == .both || perm.type == .all
        case .none: return false
        }
    }

    func typeOf(_ name: String) -> PermissionType? {
        if !isInitialized { return nil }
        guard let perm = permissions[name], perm.type.hasAccess else { return nil }
        return perm.type
    }

    func canAll(_ names: [String]) -> Bool { names.allSatisfy(can) }

    func canAny(_ names: [String]) -> Bool { names.contains(where: can) }

    func fetchPermissions(userId: Int, companyId: Int, force: Bool = false) async {
        if companyId == 0 {
            debugLog("[PERM] companyId=0, skip fetch")
            return
        }

        currentFetchUserId = userId

        if !force {
            if let cached = storage.getPermissionCache(), !cached.isExpired(), cached.isValidFor(userId, companyId) {
                loadFromCache(cached)
                debugLog("[PERM] Cache hit: \(permissions.count) permissions")
                return
            }
        }

        isLoading = true
        errorMessage = nil

        do {
            let allPermissions = try await fetchAllPages(userId)

            if currentFetchUserId != userId {
                debugLog("[PERM] Fetch discarded for userId=\(userId) (entity changed)")
                isLoading = false
                return
            }

            permissions = Dictionary(allPermissions.map { ($0.name, $0) }, uniquingKeysWith: { _, last in last })
            isInitialized = true

            let now = DateTime.now()
            lastFetchedAt = now
            storage.savePermissionCache(PermissionCache(permissions: allPermissions, fetchedAt: now, userId: userId, companyId: companyId))

            debugLog("[PERM] Fetched \(permissions.count) permissions from API")
        } catch let e as ApiException {
            errorMessage = e.message ?? L10n.generalError
            debugLog("[PERM] DioException: \(e.type) | \(e.message ?? "")")
            tryLoadStaleCache(userId, companyId)
        } catch {
            errorMessage = L10n.generalError
            debugLog("[PERM] Error: \(error)")
            tryLoadStaleCache(userId, companyId)
        }
        isLoading = false
    }

    private func fetchAllPages(_ userId: Int) async throws -> [PermissionModel] {
        var all: [PermissionModel] = []
        var page = 1
        var lastPage = 1

        repeat {
            let response = try await api.get("/users/\(userId)/permissions", queryParameters: ["page": page, "per_page": 100])
            if response.statusCode != 200 { break }
            let raw = response.json
            let dataList = raw["data"] as? [Any] ?? []
            all.append(contentsOf: dataList.compactMap { $0 as? JSON }.map { PermissionModel.fromJson($0) })
            let meta = JsonParser.pageMeta(raw)
            lastPage = JsonParser.toInt(meta["last_page"]) ?? 1
            page += 1
        } while page <= lastPage

        return all
    }

    private func loadFromCache(_ cached: PermissionCache) {
        permissions = Dictionary(cached.permissions.map { ($0.name, $0) }, uniquingKeysWith: { _, last in last })
        isInitialized = true
        lastFetchedAt = cached.fetchedAt
    }

    private func tryLoadStaleCache(_ userId: Int, _ companyId: Int) {
        if let stale = storage.getPermissionCache(), stale.isValidFor(userId, companyId) {
            permissions = Dictionary(stale.permissions.map { ($0.name, $0) }, uniquingKeysWith: { _, last in last })
            isInitialized = true
            debugLog("[PERM] Stale cache loaded: \(permissions.count) permissions")
        } else {
            debugLog("[PERM] No cache available, fail-closed")
        }
    }

    func clearPermissions() {
        permissions.removeAll()
        isInitialized = false
        errorMessage = nil
        currentFetchUserId = nil
        lastFetchedAt = nil
        storage.clearPermissionCache()
        debugLog("[PERM] Permissions cleared")
    }

    func resetState() {
        permissions.removeAll()
        isInitialized = false
        errorMessage = nil
        currentFetchUserId = nil
        lastFetchedAt = nil
    }
}
