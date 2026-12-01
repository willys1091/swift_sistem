import FirebaseCore
import FirebaseMessaging
import UIKit
import UserNotifications

typealias PushTapHandler = (JSON) -> Bool

final class PushNotificationService: NSObject {
    static let shared = PushNotificationService()

    private static let logoutBudget: Double = 5
    private static let tokenTimeout: Double = 15

    private var api: ApiService?
    private var storage: StorageService?
    private var onTap: PushTapHandler?
    private var onMessage: (() -> Void)?

    private var pendingTap: JSON?
    private(set) var token: String?
    private var registeredToken: String?
    private var registeredSession: String?
    private var registering: Task<Void, Never>?
    private var registeringSession: String?
    private var deletingLocal: Task<Void, Never>?
    private(set) var isAvailable = false
    private var initialized = false
    private var routingReady = false

    private override init() {
        super.init()
    }

    func configure(onTap: PushTapHandler? = nil, onMessage: (() -> Void)? = nil) {
        if initialized { return }
        initialized = true
        self.onTap = onTap
        self.onMessage = onMessage

        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else {
            debugLog("[PUSH] Firebase tidak terkonfigurasi, push dinonaktifkan: GoogleService-Info.plist tidak ada atau tidak valid")
            return
        }
        guard Self.isUsable(options) else {
            debugLog("[PUSH] GoogleService-Info.plist bukan untuk app iOS \(Bundle.main.bundleIdentifier ?? "-") (BUNDLE_ID \(options.bundleID), GOOGLE_APP_ID \(options.googleAppID)), push dinonaktifkan")
            return
        }

        if FirebaseApp.app() == nil {
            FirebaseApp.configure(options: options)
        }
        isAvailable = true

        Messaging.messaging().delegate = self
        UNUserNotificationCenter.current().delegate = self
        UIApplication.shared.registerForRemoteNotifications()
    }

    private static func isUsable(_ options: FirebaseOptions) -> Bool {
        options.bundleID == Bundle.main.bundleIdentifier
            && options.googleAppID.range(of: "^1:[0-9]+:ios:[0-9a-f]+\\z", options: .regularExpression) != nil
            && !options.gcmSenderID.isEmpty
            && !(options.projectID ?? "").isEmpty
            && (options.apiKey ?? "").range(of: "^A[A-Za-z0-9_-]{38}\\z", options: .regularExpression) != nil
    }

    func attach(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func setApnsToken(_ deviceToken: Data) {
        guard isAvailable else { return }
        Messaging.messaging().apnsToken = deviceToken
    }

    func start() async {
        if !isAvailable { return }
        _ = await requestPermission()
        await registerToken()
    }

    func requestPermission() async -> Bool {
        if !isAvailable { return false }

        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            debugLog("[PUSH] Gagal meminta izin notifikasi: \(error)")
            return false
        }
    }

    func handleTap(_ data: JSON) {
        pendingTap = data
        if routingReady { flushPendingTap() }
    }

    func markRoutingReady() {
        routingReady = true
        flushPendingTap()
    }

    func flushPendingTap() {
        guard let data = pendingTap, let handler = onTap else { return }
        if handler(data) { pendingTap = nil }
    }

    private func session() -> String? {
        guard let bearer = storage?.getToken(), !bearer.isEmpty, let entity = storage?.getSelectedEntity() else { return nil }
        let id = JsonParser.toStr(entity["id"]) ?? "null"
        let companyId = JsonParser.toStr(entity["companyId"]) ?? "null"
        return "\(bearer)|\(id)|\(companyId)|\(L10n.languageCode)"
    }

    func registerToken() async {
        if !isAvailable || api == nil { return }

        guard let session = session() else { return }

        let running = registering
        if let running, registeringSession == session {
            await running.value
            return
        }

        let job = Task { [weak self] in
            await running?.value
            await self?.register(session)
        }
        registering = job
        registeringSession = session
        await job.value
        if registering == job {
            registering = nil
            registeringSession = nil
        }
    }

    private func register(_ session: String) async {
        guard let api, self.session() == session else { return }

        do {
            await deletingLocal?.value
            if token == nil {
                token = try await within(Self.tokenTimeout) { try await Messaging.messaging().token() }
            }
            guard let token else { return }

            if registeredToken == token && registeredSession == session { return }

            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

            _ = try await api.post("/device-token", data: [
                "token": token,
                "platform": "ios",
                "device_name": deviceName(),
                "app_version": version,
                "locale": L10n.languageCode,
            ] as [String: Any])

            if self.session() != session { return }
            registeredToken = token
            registeredSession = session
            if let latest = self.token, latest != token { await register(session) }
        } catch {
            debugLog("[PUSH] Gagal mendaftarkan device token: \(error)")
        }
    }

    func unregisterToken() async {
        pendingTap = nil

        if isAvailable && api != nil {
            do {
                try await within(Self.logoutBudget) { try await self.deleteServerToken() }
            } catch {
                debugLog("[PUSH] Gagal menghapus device token: \(error)")
            }
        }

        registeredToken = nil
        registeredSession = nil

        if isAvailable { deleteLocalToken() }
    }

    private func deleteServerToken() async throws {
        await registering?.value

        guard let api, let token = registeredToken ?? self.token, session() != nil else { return }

        _ = try await api.delete("/device-token", data: ["token": token])
    }

    func forgetSession() {
        pendingTap = nil
        registeredToken = nil
        registeredSession = nil

        if !isAvailable { return }
        deleteLocalToken()
    }

    @discardableResult
    private func deleteLocalToken() -> Task<Void, Never> {
        token = nil
        let job = Task {
            await self.deleteFirebaseToken()
        }
        deletingLocal = job
        return job
    }

    private func deleteFirebaseToken() async {
        do {
            try await within(Self.logoutBudget) { try await Messaging.messaging().deleteToken() }
            token = nil
        } catch {
            debugLog("[PUSH] Gagal menghapus token FCM lokal: \(error)")
        }
    }

    private func deviceName() -> String {
        let raw = ProcessInfo.processInfo.operatingSystemVersionString
        return raw.utf16.count > 255 ? String(decoding: Array(raw.utf16.prefix(255)), as: UTF16.self) : raw
    }

    private func within<T>(_ seconds: Double, _ work: @escaping () async throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<T, Error>) in
            let once = PushOnce()
            Task {
                do {
                    let value = try await work()
                    if once.claim() { continuation.resume(returning: value) }
                } catch {
                    if once.claim() { continuation.resume(throwing: error) }
                }
            }
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                if once.claim() { continuation.resume(throwing: PushTimeout(seconds: seconds)) }
            }
        }
    }
}

extension PushNotificationService: MessagingDelegate {
    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        Task { @MainActor in
            self.token = fcmToken
            await self.registerToken()
        }
    }
}

extension PushNotificationService: UNUserNotificationCenterDelegate {
    @MainActor func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        onMessage?()
        return [.banner, .sound, .list]
    }

    @MainActor func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        var data = JSON()
        for (key, value) in response.notification.request.content.userInfo {
            if let key = key as? String, key != "aps" { data[key] = value }
        }
        handleTap(data)
    }
}

private struct PushTimeout: Error, CustomStringConvertible {
    let seconds: Double

    var description: String { "TimeoutException after \(seconds) s" }
}

private final class PushOnce {
    private var done = false

    func claim() -> Bool {
        if done { return false }
        done = true
        return true
    }
}
