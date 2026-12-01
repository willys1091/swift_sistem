import Foundation
import Observation

@Observable
final class ApprovalViewModel {
    private let api: ApiService
    private let storage: StorageService
    private var generation = 0

    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var errorStatusCode: Int?
    private(set) var approvals: [ApprovalModel] = []

    var pendingApprovals: [ApprovalModel] { approvals.filter { $0.isPending } }
    var pendingCount: Int { pendingApprovals.count }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    func resetState() {
        generation += 1
        approvals = []
        isLoading = false
        errorMessage = nil
        errorStatusCode = nil
    }

    func fetchApprovals() async {
        let generation = self.generation
        isLoading = true
        errorMessage = nil
        errorStatusCode = nil

        do {
            let response = try await api.get("/approvals")
            if generation != self.generation { return }
            let data = response.data
            let list: Any?
            if let map = data as? JSON {
                list = map["data"] ?? map["approvals"] ?? [Any]()
            } else {
                list = data
            }
            guard let items = list as? [Any] else {
                throw ApprovalTypeError(value: list, type: "List<dynamic>")
            }
            approvals = try items.map { e in
                guard let map = e as? JSON else {
                    throw ApprovalTypeError(value: e, type: "Map<String, dynamic>")
                }
                return try ApprovalModel.fromJson(map)
            }
        } catch let e as ApiException {
            if generation != self.generation { return }
            errorMessage = e.dioString
            errorStatusCode = e.statusCode
        } catch let e as ApprovalTypeError {
            errorMessage = e.description
        } catch {
            if generation != self.generation { return }
            errorMessage = "\(error)"
        }
        isLoading = false
    }

    func approve(_ id: Int) async -> Bool {
        do {
            _ = try await api.post("/approvals/\(id)/approve", data: JSON())
            approvals = approvals.map { a in
                if a.id == id {
                    return ApprovalModel(
                        id: a.id,
                        title: a.title,
                        description: a.description,
                        module: a.module,
                        moduleLabel: a.moduleLabel,
                        requestedByName: a.requestedByName,
                        requestedByAvatar: a.requestedByAvatar,
                        requestedAt: a.requestedAt,
                        status: .approved,
                        extraData: a.extraData
                    )
                }
                return a
            }
            return true
        } catch {
            return false
        }
    }

    func reject(_ id: Int, reason: String? = nil) async -> Bool {
        do {
            _ = try await api.post("/approvals/\(id)/reject", data: [
                "reason": reason,
            ] as [String: Any?])
            approvals = approvals.map { a in
                if a.id == id {
                    return ApprovalModel(
                        id: a.id,
                        title: a.title,
                        description: a.description,
                        module: a.module,
                        moduleLabel: a.moduleLabel,
                        requestedByName: a.requestedByName,
                        requestedByAvatar: a.requestedByAvatar,
                        requestedAt: a.requestedAt,
                        status: .rejected,
                        extraData: a.extraData
                    )
                }
                return a
            }
            return true
        } catch {
            return false
        }
    }
}

private extension ApiException {
    var dioString: String {
        let pretty: String
        switch type {
        case .connectionTimeout: pretty = "connection timeout"
        case .sendTimeout: pretty = "send timeout"
        case .receiveTimeout: pretty = "receive timeout"
        case .badCertificate: pretty = "bad certificate"
        case .badResponse: pretty = "bad response"
        case .cancel: pretty = "request cancelled"
        case .connectionError: pretty = "connection error"
        case .unknown: pretty = "unknown"
        }
        var s = "DioException [\(pretty)]: \(message ?? "null")"
        if let message {
            s += "\nError: \(message)"
        }
        return s
    }
}
