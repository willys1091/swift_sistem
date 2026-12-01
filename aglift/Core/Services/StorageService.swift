import Foundation

final class StorageService {
    static let keyPrefix = "flutter."

    private static let keyToken = "auth_token"
    private static let keyUser = "user_data"
    private static let keyEntity = "selected_entity"

    private static let keyPermissions = "permission_cache"
    private static let keyPermFetchedAt = "permission_fetched_at"
    private static let keyPermUserId = "permission_user_id"
    private static let keyPermCompanyId = "permission_company_id"

    private let prefs = PrefixedDefaults(prefix: StorageService.keyPrefix)

    func saveToken(_ token: String) {
        prefs.set(token, forKey: Self.keyToken)
    }

    func getToken() -> String? {
        prefs.string(forKey: Self.keyToken)
    }

    func clearToken() {
        prefs.removeObject(forKey: Self.keyToken)
    }

    func saveUserData(_ userJson: JSON) {
        prefs.set(jsonEncode(userJson), forKey: Self.keyUser)
    }

    func getUserData() -> JSON? {
        guard let raw = prefs.string(forKey: Self.keyUser) else { return nil }
        return jsonDecode(raw) as? JSON
    }

    func saveSelectedEntity(_ entityJson: JSON) {
        prefs.set(jsonEncode(entityJson), forKey: Self.keyEntity)
    }

    func getSelectedEntity() -> JSON? {
        guard let raw = prefs.string(forKey: Self.keyEntity) else { return nil }
        return jsonDecode(raw) as? JSON
    }

    func clearEntity() {
        prefs.removeObject(forKey: Self.keyEntity)
    }

    func setString(_ key: String, _ value: String) {
        prefs.set(value, forKey: key)
    }

    func getString(_ key: String) -> String? {
        prefs.string(forKey: key)
    }

    func setBool(_ key: String, _ value: Bool) {
        prefs.set(value, forKey: key)
    }

    func getBool(_ key: String) -> Bool? {
        prefs.object(forKey: key) == nil ? nil : prefs.bool(forKey: key)
    }

    func remove(_ key: String) {
        prefs.removeObject(forKey: key)
    }

    func clearAll() {
        prefs.removeAll()
    }

    func savePermissionCache(_ cache: PermissionCache) {
        let jsonList = cache.permissions.map { $0.toJson() }
        prefs.set(jsonEncode(jsonList), forKey: Self.keyPermissions)
        prefs.set(cache.fetchedAt.toIso8601String(), forKey: Self.keyPermFetchedAt)
        prefs.set(String(cache.userId), forKey: Self.keyPermUserId)
        prefs.set(String(cache.companyId), forKey: Self.keyPermCompanyId)
    }

    func getPermissionCache() -> PermissionCache? {
        guard let raw = prefs.string(forKey: Self.keyPermissions) else { return nil }
        guard let fetchedAtStr = prefs.string(forKey: Self.keyPermFetchedAt),
              let userIdStr = prefs.string(forKey: Self.keyPermUserId),
              let companyIdStr = prefs.string(forKey: Self.keyPermCompanyId) else { return nil }
        guard let fetchedAt = DateTime.tryParse(fetchedAtStr),
              let userId = Int(userIdStr),
              let companyId = Int(companyIdStr) else { return nil }
        let jsonList = jsonDecode(raw) as? [Any] ?? []
        let permissions = jsonList.compactMap { $0 as? JSON }.map { PermissionModel.fromJson($0) }
        return PermissionCache(permissions: permissions, fetchedAt: fetchedAt, userId: userId, companyId: companyId)
    }

    func clearPermissionCache() {
        prefs.removeObject(forKey: Self.keyPermissions)
        prefs.removeObject(forKey: Self.keyPermFetchedAt)
        prefs.removeObject(forKey: Self.keyPermUserId)
        prefs.removeObject(forKey: Self.keyPermCompanyId)
    }
}

struct PrefixedDefaults {
    let prefix: String
    private var defaults: UserDefaults { .standard }

    func set(_ value: Any?, forKey key: String) { defaults.set(value, forKey: prefix + key) }
    func string(forKey key: String) -> String? { defaults.string(forKey: prefix + key) }
    func bool(forKey key: String) -> Bool { defaults.bool(forKey: prefix + key) }
    func object(forKey key: String) -> Any? { defaults.object(forKey: prefix + key) }
    func removeObject(forKey key: String) { defaults.removeObject(forKey: prefix + key) }

    func removeAll() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
}
