import Foundation
import Observation

@Observable
final class AppVersionViewModel {
    static let timeout: Swift.Duration = .seconds(5)

    private let api: ApiService
    @ObservationIgnored private(set) var pending: Task<UpdateDecision, Never>?

    init(api: ApiService, storage: StorageService) {
        self.api = api
    }

    func start() -> Task<UpdateDecision, Never> {
        let task = Task { await check() }
        pending = task
        return task
    }

    func check() async -> UpdateDecision {
        guard let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return .none
        }

        guard let response = await fetch(), response.statusCode == 200, let body = response.data as? JSON else {
            return .none
        }
        return Self.decide(current, body)
    }

    private func fetch() async -> ApiResponse? {
        let api = self.api
        return await withCheckedContinuation { (continuation: CheckedContinuation<ApiResponse?, Never>) in
            let once = FirstResult()
            Task {
                do {
                    let response = try await api.get("/app-version")
                    if once.claim() { continuation.resume(returning: response) }
                } catch {
                    if once.claim() {
                        debugLog("App version check failed: \(error)")
                        continuation.resume(returning: nil)
                    }
                }
            }
            Task {
                try? await Task.sleep(for: Self.timeout)
                if once.claim() {
                    debugLog("App version check failed: timeout")
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    static func decide(_ current: String, _ body: JSON) -> UpdateDecision {
        guard let payload = AppVersionResponse.fromJson(body).payload else { return .none }

        if payload.storeUrl.isEmpty { return .none }

        return UpdateDecision(
            forceUpdate: isLower(current, payload.latestVersion),
            currentVersion: current,
            payload: payload
        )
    }

    static func isLower(_ a: String, _ b: String) -> Bool {
        let pa = parse(a)
        let pb = parse(b)
        let len = max(pa.count, pb.count)
        for i in 0..<len {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x < y }
        }
        return false
    }

    static func parse(_ v: String) -> [Int] {
        let clean = (v.components(separatedBy: "+").first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return clean
            .components(separatedBy: ".")
            .map { Int($0.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)) ?? 0 }
    }
}

private final class FirstResult {
    private var done = false

    func claim() -> Bool {
        if done { return false }
        done = true
        return true
    }
}
