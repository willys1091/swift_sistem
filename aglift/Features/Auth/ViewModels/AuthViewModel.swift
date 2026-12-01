import Foundation
import Observation

@Observable
final class AuthViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var isAuthenticated = false
    private(set) var currentUser: AuthPayload?

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
        checkAuthStatus()
    }

    func checkAuthStatus() {
        if let token = storage.getToken(), !token.isEmpty {
            isAuthenticated = true
            if let userData = storage.getUserData() {
                currentUser = AuthPayload.fromJson(userData)
            }
        } else {
            isAuthenticated = false
            currentUser = nil
        }
    }

    func login(_ email: String, _ password: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await api.post("/login", data: ["email": email, "password": password])
            let jsonData = response.data
            debugLog("[LOGIN] Status: \(response.statusCode)")
            debugLog("[LOGIN] Response: \(jsonData.map { JsonParser.dartString($0) } ?? "null")")

            if response.statusCode == 200 || response.statusCode == 201 {
                guard let map = jsonData as? JSON else {
                    debugLog("[LOGIN] ERROR: response bukan Map")
                    errorMessage = L10n.generalError
                    return false
                }

                let authResponse = AuthResponse.fromJson(map)
                let payload = authResponse.payload

                guard let payload, let token = payload.token else {
                    debugLog("[LOGIN] ERROR: payload/token null")
                    errorMessage = authResponse.message ?? L10n.loginFailed
                    return false
                }

                storage.saveToken(token)
                storage.saveUserData(JsonBody.normalize(payload.toJson()) as? JSON ?? [:])
                currentUser = payload
                isAuthenticated = true
                debugLog("[LOGIN] Sukses!")
                return true
            }

            errorMessage = L10n.serverErrorCode("\(response.statusCode)")
            return false
        } catch let e as ApiException {
            debugLog("[LOGIN] DioException: \(e.type) | \(e.message ?? "")")
            if let errorData = e.responseData as? JSON {
                errorMessage = (errorData["message"] as? String) ?? e.message
            } else {
                errorMessage = e.message ?? L10n.noInternetConnection
            }
            return false
        } catch {
            errorMessage = L10n.generalError
            debugLog("[LOGIN] Unexpected error: \(error)")
            return false
        }
    }

    func changePassword(current: String, new: String, confirm: String) async -> (ok: Bool, statusCode: Int?, message: String?) {
        do {
            let response = try await api.post("/change-password", data: [
                "current_password": current,
                "new_password": new,
                "new_password_confirmation": confirm,
            ])
            let ok = response.statusCode == 200 || response.statusCode == 201
            return (ok, response.statusCode, ok ? nil : Self.messageOf(response.data) { response.orderedEntries($0, at: $1) })
        } catch let e as ApiException {
            debugLog("[CHANGE_PASSWORD] DioException: \(e.type) | \(e.statusCode.map(String.init) ?? "null")")
            return (false, e.statusCode, Self.messageOf(e.responseData) { e.orderedEntries($0, at: $1) })
        } catch {
            debugLog("[CHANGE_PASSWORD] Unexpected error: \(error)")
            return (false, nil, nil)
        }
    }

    private static func messageOf(_ data: Any?, entries: (JSON, String) -> [(key: String, value: Any)]) -> String? {
        guard let map = data as? JSON else { return nil }
        for key in ["errors", "message"] {
            guard let errors = map[key] as? JSON else { continue }
            for (_, value) in entries(errors, key) {
                if let text = value as? String, !text.isEmpty { return text }
                if let list = value as? [Any], let first = list.first as? String { return first }
            }
        }
        if let message = map["message"] as? String, !message.isEmpty { return message }
        return nil
    }

    func logout() async {
        await PushNotificationService.shared.unregisterToken()
        storage.clearAll()
        isAuthenticated = false
        currentUser = nil
    }
}
