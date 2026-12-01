import Foundation
import Observation

@Observable
final class EntityViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var entities: [EntityModel] = []
    private(set) var selectedEntity: EntityModel?
    private(set) var userPrefersDark: Bool?
    @ObservationIgnored private var detailsLoadedForId: Int?

    var hasEntity: Bool { selectedEntity != nil }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
        restoreEntity()
    }

    private func restoreEntity() {
        if let data = storage.getSelectedEntity() {
            selectedEntity = EntityModel.fromStorage(data)
        }
    }

    func fetchAndAutoSelect() async -> Bool {
        await fetchWorkspaces()
        if entities.count == 1 && selectedEntity == nil {
            selectEntity(entities[0])
            return true
        }
        return hasEntity && entities.count == 1
    }

    func fetchWorkspaces() async {
        isLoading = true
        errorMessage = nil

        do {
            let response = try await api.get("/workspace")
            if response.statusCode == 200 {
                let json = response.json
                let rawList = (json["data"] as? [Any]) ?? (json["payload"] as? [Any]) ?? []
                entities = rawList.compactMap { $0 as? JSON }.map { EntityModel.fromJson($0) }

                if let current = selectedEntity, let fresh = entities.first(where: { $0.id == current.id }) {
                    selectedEntity = fresh.copyWith(
                        userEmail: fresh.userEmail ?? current.userEmail,
                        department: detailsLoadedForId == current.id ? current.department : nil
                    )
                }
                debugLog("[ENTITY] Loaded \(entities.count) workspace(s)")
            }
        } catch let e as ApiException {
            errorMessage = e.message ?? L10n.entityLoadFailed
            debugLog("[ENTITY] DioException: \(e.type) | \(e.message ?? "")")
        } catch {
            errorMessage = L10n.generalError
            debugLog("[ENTITY] Error: \(error)")
        }
        isLoading = false
    }

    func fetchUserDetails() async {
        guard let entity = selectedEntity else { return }

        do {
            let response = try await api.get("/users/\(entity.id)/details")
            if response.statusCode == 200, selectedEntity?.id == entity.id {
                let data = (response.json["data"] as? JSON) ?? (response.data as? JSON) ?? [:]
                let dept = data["department"] as? JSON ?? [:]
                if let current = selectedEntity {
                    selectedEntity = current.copyWith(
                        userEmail: JsonParser.toStr(data["email"] ?? current.userEmail),
                        department: JsonParser.toStr(dept["team_name"])
                    )
                    detailsLoadedForId = entity.id
                }
                debugLog("[ENTITY] User details loaded for id=\(entity.id)")
            }
        } catch let e as ApiException {
            debugLog("[ENTITY] fetchUserDetails error: \(e.message ?? "")")
        } catch {
            debugLog("[ENTITY] fetchUserDetails unexpected: \(error)")
        }

        guard selectedEntity?.id == entity.id else { return }
        do {
            let themeResponse = try await api.get("/users/\(entity.id)")
            if themeResponse.statusCode == 200, selectedEntity?.id == entity.id {
                let data = (themeResponse.json["data"] as? JSON) ?? (themeResponse.data as? JSON) ?? [:]
                userPrefersDark = JsonParser.toInt(data["dark_theme"]) == 1
                debugLog("[ENTITY] dark_theme=\(String(describing: userPrefersDark))")
            }
        } catch let e as ApiException {
            debugLog("[ENTITY] fetchUserTheme error: \(e.message ?? "")")
        } catch {
            debugLog("[ENTITY] fetchUserTheme unexpected: \(error)")
        }
    }

    func selectEntity(_ entity: EntityModel) {
        selectedEntity = entity
        detailsLoadedForId = nil
        storage.saveSelectedEntity(entity.toJson())
        debugLog("[ENTITY] Selected: \(entity.companyName) (userId=\(entity.id), companyId=\(String(describing: entity.companyId)))")
    }

    func clearEntity() {
        selectedEntity = nil
        detailsLoadedForId = nil
        storage.clearEntity()
    }
}
