import Foundation
import Observation

enum LoginStep {
    case signedIn
    case twoFactor
    case failed
}

enum TwoFactorError {
    case wrongCode
    case methodUnavailable
    case expired
    case tooManyAttempts
    case emailUnavailable
    case serverNotReady
    case network
    case unknown
}

struct TwoFactorResult {
    let error: TwoFactorError?
    let serverMessage: String?
    let expiresIn: Int?

    static func ok(expiresIn: Int? = nil) -> TwoFactorResult {
        TwoFactorResult(error: nil, serverMessage: nil, expiresIn: expiresIn)
    }

    static func failed(_ error: TwoFactorError, serverMessage: String? = nil) -> TwoFactorResult {
        TwoFactorResult(error: error, serverMessage: serverMessage, expiresIn: nil)
    }

    var ok: Bool { error == nil }
}

@Observable
final class AuthViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var isAuthenticated = false
    private(set) var currentUser: AuthPayload?
    private(set) var challenge: TwoFactorChallenge?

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

    func login(_ email: String, _ password: String) async -> LoginStep {
        isLoading = true
        errorMessage = nil
        challenge = nil
        defer { isLoading = false }

        do {
            let response = try await api.post("/login", data: ["email": email, "password": password])
            let jsonData = response.data
            debugLog("[LOGIN] Status: \(response.statusCode)")
            debugLog("[LOGIN] Bentuk respons: \(Self.redactedShape(jsonData))")

            if response.statusCode == 200 || response.statusCode == 201 {
                guard let json = jsonData as? JSON else {
                    debugLog("[LOGIN] ERROR: response bukan Map")
                    errorMessage = L10n.generalError
                    return .failed
                }

                if TwoFactorChallenge.isChallengeResponse(json) {
                    guard let challenge = (json["data"] as? JSON).flatMap({ TwoFactorChallenge.fromJson($0) }) else {
                        debugLog("[LOGIN] ERROR: challenge 2FA tidak valid")
                        errorMessage = L10n.twoFactorFailed
                        return .failed
                    }
                    debugLog("[LOGIN] Butuh 2FA: \(challenge.methods.map(\.apiValue))")
                    self.challenge = challenge
                    return .twoFactor
                }

                let authResponse = AuthResponse.fromJson(json)
                if !saveSession(authResponse.payload) {
                    debugLog("[LOGIN] ERROR: payload/token null")
                    errorMessage = authResponse.message ?? L10n.loginFailed
                    return .failed
                }
                debugLog("[LOGIN] Sukses!")
                return .signedIn
            }

            errorMessage = L10n.serverErrorCode("\(response.statusCode)")
            return .failed
        } catch let e as ApiException {
            debugLog("[LOGIN] DioException: \(e.type) | \(e.statusCode.map(String.init) ?? "null")")
            debugLog("[LOGIN] Respons error: \(Self.redactedShape(e.responseData))")
            if let errorData = e.responseData as? JSON {
                errorMessage = (errorData["message"] as? String) ?? e.message
            } else {
                errorMessage = e.message ?? L10n.noInternetConnection
            }
            return .failed
        } catch {
            errorMessage = L10n.generalError
            debugLog("[LOGIN] Unexpected error: \(error)")
            return .failed
        }
    }

    func verifyTwoFactor(challenge: TwoFactorChallenge, method: TwoFactorMethod, code: String) async -> TwoFactorResult {
        do {
            let response = try await api.post("/login/two-factor", data: [
                "challenge_token": challenge.token,
                "method": method.apiValue,
                "code": code,
            ])
            let data = response.data
            let payload = (data as? JSON).flatMap { AuthResponse.fromJson($0).payload }
            if !saveSession(payload) {
                return .failed(.unknown, serverMessage: Self.messageOf(data) { response.orderedEntries($0, at: $1) })
            }
            self.challenge = nil
            return .ok()
        } catch let e as ApiException {
            debugLog("[2FA] verify gagal: \(e.type) | \(e.statusCode.map(String.init) ?? "null")")
            debugLog("[2FA] Respons error: \(Self.redactedShape(e.responseData))")
            return Self.twoFactorFailure(e)
        } catch {
            debugLog("[2FA] verify error: \(error)")
            return .failed(.unknown)
        }
    }

    func resendTwoFactorCode(_ challenge: TwoFactorChallenge) async -> TwoFactorResult {
        do {
            let response = try await api.post("/login/two-factor/resend", data: ["challenge_token": challenge.token])
            let inner = (response.data as? JSON)?["data"] as? JSON
            return .ok(expiresIn: inner.flatMap { JsonParser.toInt($0["expires_in"]) })
        } catch let e as ApiException {
            debugLog("[2FA] resend gagal: \(e.type) | \(e.statusCode.map(String.init) ?? "null")")
            debugLog("[2FA] Respons error: \(Self.redactedShape(e.responseData))")
            return Self.twoFactorFailure(e)
        } catch {
            debugLog("[2FA] resend error: \(error)")
            return .failed(.unknown)
        }
    }

    func clearChallenge() {
        if challenge == nil { return }
        challenge = nil
    }

    private static func twoFactorFailure(_ e: ApiException) -> TwoFactorResult {
        guard let status = e.statusCode else { return .failed(.network) }
        let data = e.responseData
        let errors = (data as? JSON)?["errors"] as? JSON
        let errorKeys = errors.map { e.keyOrder("errors") ?? Array($0.keys) } ?? []
        let error: TwoFactorError
        switch status {
        case 401: error = .expired
        case 429: error = .tooManyAttempts
        case 400: error = .emailUnavailable
        case 503: error = .serverNotReady
        case 422 where errorKeys.contains("method"): error = .methodUnavailable
        case 422 where errorKeys.contains("code"): error = .wrongCode
        default: error = .unknown
        }
        return .failed(error, serverMessage: messageOf(data) { e.orderedEntries($0, at: $1) })
    }

    private static func redactedShape(_ value: Any?, _ depth: Int = 0) -> String {
        #if DEBUG
        return JsonParser.dartString(redacted(value, depth))
        #else
        return "…"
        #endif
    }

    private static func redacted(_ value: Any?, _ depth: Int) -> Any {
        if depth > 4 { return "…" }
        if let map = value as? JSON {
            var result: JSON = [:]
            for (key, inner) in map {
                result[key] = key.lowercased().contains(/token|password|secret/) ? "***" : redacted(inner, depth + 1)
            }
            return result
        }
        if let list = value as? [Any] { return list.map { redacted($0, depth + 1) } }
        return value ?? NSNull()
    }

    private func saveSession(_ payload: AuthPayload?) -> Bool {
        guard let payload, let token = payload.token, !token.isEmpty else { return false }
        storage.saveToken(token)
        storage.saveUserData(JsonBody.normalize(payload.toJson()) as? JSON ?? [:])
        currentUser = payload
        isAuthenticated = true
        return true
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
