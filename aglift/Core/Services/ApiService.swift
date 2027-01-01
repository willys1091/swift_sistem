import Foundation

enum ApiExceptionType {
    case connectionTimeout
    case sendTimeout
    case receiveTimeout
    case badCertificate
    case badResponse
    case cancel
    case connectionError
    case unknown
}

struct ApiException: Error, LocalizedError, CustomStringConvertible {
    let type: ApiExceptionType
    let statusCode: Int?
    let responseData: Any?
    let message: String?
    var rawData: Data? = nil

    var errorDescription: String? { message }

    var responseMap: JSON? { responseData as? JSON }

    var description: String {
        let name: String
        switch type {
        case .connectionTimeout: name = "connection timeout"
        case .sendTimeout: name = "send timeout"
        case .receiveTimeout: name = "receive timeout"
        case .badCertificate: name = "bad certificate"
        case .badResponse: name = "bad response"
        case .cancel: name = "request cancelled"
        case .connectionError: name = "connection error"
        case .unknown: name = "unknown"
        }
        return "DioException [\(name)]: \(message ?? "null")"
    }

    func keyOrder(_ path: String...) -> [String]? {
        OrderedJSON.keys(in: rawData, at: path)
    }

    func orderedEntries(_ map: JSON, at path: String...) -> [(key: String, value: Any)] {
        JsonParser.orderedEntries(map, keyOrder: OrderedJSON.keys(in: rawData, at: path))
    }
}

struct ApiResponse {
    let statusCode: Int
    let data: Any?
    let headers: [AnyHashable: Any]
    var rawData: Data = Data()

    var json: JSON { data as? JSON ?? [:] }

    func keyOrder(_ path: String...) -> [String]? {
        OrderedJSON.keys(in: rawData, at: path)
    }

    func orderedEntries(_ map: JSON, at path: String...) -> [(key: String, value: Any)] {
        JsonParser.orderedEntries(map, keyOrder: OrderedJSON.keys(in: rawData, at: path))
    }
}

struct MultipartFile {
    let data: Data
    let filename: String
    let contentType: String

    static func fromFile(_ path: String, filename: String? = nil) throws -> MultipartFile {
        let url = URL(fileURLWithPath: path)
        let data = try Data(contentsOf: url)
        let name = filename ?? url.lastPathComponent
        return MultipartFile(data: data, filename: name, contentType: MimeType.of(name))
    }

    static func fromBytes(_ data: Data, filename: String) -> MultipartFile {
        MultipartFile(data: data, filename: filename, contentType: MimeType.of(filename))
    }
}

struct FormData {
    var fields: [(String, String)] = []
    var files: [(String, MultipartFile)] = []

    init() {}

    static func fromMap(_ map: [String: Any?]) -> FormData {
        var form = FormData()
        for (key, value) in map {
            form.append(key, value)
        }
        return form
    }

    mutating func append(_ key: String, _ value: Any?) {
        guard let value else { return }
        if let file = value as? MultipartFile {
            files.append((key, file))
        } else if let list = value as? [Any] {
            for item in list {
                if let file = item as? MultipartFile {
                    files.append((key, file))
                } else {
                    fields.append((key, JsonParser.dartString(item)))
                }
            }
        } else if !(value is NSNull) {
            fields.append((key, JsonParser.dartString(value)))
        }
    }
}

private final class RequestPhaseProbe: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    var requestStarted = false

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        requestStarted = metrics.transactionMetrics.last?.requestStartDate != nil
    }
}

final class ApiService {
    private let storage: StorageService
    private let session: URLSession

    init(storage: StorageService) {
        self.storage = storage
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        session = URLSession(configuration: configuration, delegate: nil, delegateQueue: .main)
    }

    var baseUrl: String { AppStrings.baseUrl }

    func get(_ path: String, queryParameters: QueryParams? = nil) async throws -> ApiResponse {
        try await send("GET", path, query: queryParameters, body: nil)
    }

    func post(_ path: String, data: Any? = nil) async throws -> ApiResponse {
        try await send("POST", path, query: nil, body: data)
    }

    func put(_ path: String, data: Any? = nil) async throws -> ApiResponse {
        try await send("PUT", path, query: nil, body: data)
    }

    func patch(_ path: String, data: Any? = nil) async throws -> ApiResponse {
        try await send("PATCH", path, query: nil, body: data)
    }

    func delete(_ path: String, data: Any? = nil) async throws -> ApiResponse {
        try await send("DELETE", path, query: nil, body: data)
    }

    func upload(_ path: String, formData: FormData) async throws -> ApiResponse {
        try await send("POST", path, query: nil, body: formData)
    }

    func download(_ urlString: String, savePath: URL) async throws {
        guard let url = URL(string: urlString) else {
            throw mapped(ApiException(type: .unknown, statusCode: nil, responseData: nil, message: nil), path: urlString)
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        applyHeaders(&request, contentType: nil)
        let probe = RequestPhaseProbe()
        do {
            let session = self.session
            let (tempUrl, response) = try await Task { try await session.download(for: request, delegate: probe) }.value
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else {
                let data = try? Data(contentsOf: tempUrl)
                throw mapped(ApiException(type: .badResponse, statusCode: status, responseData: data.flatMap(parseBody), message: nil), path: urlString)
            }
            try? FileManager.default.removeItem(at: savePath)
            try FileManager.default.createDirectory(at: savePath.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: tempUrl, to: savePath)
        } catch let error as ApiException {
            throw error
        } catch let error as URLError {
            throw mapped(exception(for: error, requestStarted: probe.requestStarted), path: urlString)
        } catch {
            if (error as NSError).domain == NSPOSIXErrorDomain {
                throw mapped(ApiException(type: .connectionError, statusCode: nil, responseData: nil, message: error.localizedDescription), path: urlString)
            }
            throw error
        }
    }

    func resolve(_ path: String) -> String {
        if path.hasPrefix("http://") || path.hasPrefix("https://") { return path }
        if baseUrl.hasSuffix("/") && path.hasPrefix("/") { return baseUrl + path.dropFirst() }
        if !baseUrl.hasSuffix("/") && !path.hasPrefix("/") && !path.isEmpty { return baseUrl + "/" + path }
        return baseUrl + path
    }

    private func applyHeaders(_ request: inout URLRequest, contentType: String?) {
        request.setValue(contentType ?? "application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = storage.getToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue(L10n.languageCode, forHTTPHeaderField: "Accept-Language")
        if let entity = storage.getSelectedEntity() {
            request.setValue(JsonParser.toStr(entity["id"]) ?? "null", forHTTPHeaderField: "x-user-id")
            request.setValue(JsonParser.toStr(entity["companyId"]) ?? "null", forHTTPHeaderField: "x-company-id")
        }
    }

    private func send(_ method: String, _ path: String, query: QueryParams?, body: Any?) async throws -> ApiResponse {
        var urlString = resolve(path)
        if let query, !query.isEmpty {
            let encoded = QueryEncoder.encode(query)
            if !encoded.isEmpty {
                urlString += (urlString.contains("?") ? "&" : "?") + encoded
            }
        }
        guard let url = URL(string: urlString) else {
            throw mapped(ApiException(type: .unknown, statusCode: nil, responseData: nil, message: nil), path: path)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30

        var contentType: String? = nil
        if let form = body as? FormData {
            let boundary = "--dio-boundary-\(Int.random(in: 1_000_000_000...9_999_999_999))"
            contentType = "multipart/form-data; boundary=\(boundary)"
            request.httpBody = multipartBody(form, boundary: boundary)
        } else if let body {
            let normalized = JsonBody.normalize(body)
            if normalized is NSNull {
                request.httpBody = nil
            } else if JSONSerialization.isValidJSONObject(normalized) {
                request.httpBody = try? JSONSerialization.data(withJSONObject: normalized)
            } else if let string = normalized as? String {
                request.httpBody = Data(string.utf8)
            }
        }
        applyHeaders(&request, contentType: contentType)

        #if DEBUG
        print("→ \(method) \(path)")
        #endif

        let data: Data
        let response: URLResponse
        let probe = RequestPhaseProbe()
        do {
            let session = self.session
            (data, response) = try await withCheckedThrowingContinuation { continuation in
                let task = session.dataTask(with: request) { data, response, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else if let response {
                        continuation.resume(returning: (data ?? Data(), response))
                    } else {
                        continuation.resume(throwing: URLError(.badServerResponse))
                    }
                }
                task.delegate = probe
                task.resume()
            }
        } catch let error as URLError {
            #if DEBUG
            print("✕ nil \(error.localizedDescription)")
            #endif
            throw mapped(exception(for: error, requestStarted: probe.requestStarted), path: path)
        } catch {
            let type: ApiExceptionType = (error as NSError).domain == NSPOSIXErrorDomain ? .connectionError : .unknown
            throw mapped(ApiException(type: type, statusCode: nil, responseData: nil, message: error.localizedDescription), path: path)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let headers = (response as? HTTPURLResponse)?.allHeaderFields ?? [:]
        let parsed = parseBody(data)

        #if DEBUG
        print("← \(status) \(path)")
        #endif

        guard (200..<300).contains(status) else {
            #if DEBUG
            print("✕ \(status) bad response")
            #endif
            throw mapped(ApiException(type: .badResponse, statusCode: status, responseData: parsed, message: nil, rawData: data), path: path)
        }
        return ApiResponse(statusCode: status, data: parsed, headers: headers, rawData: data)
    }

    private func parseBody(_ data: Data) -> Any? {
        if data.isEmpty { return nil }
        if let json = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
            return JsonParser.stripNulls(json)
        }
        return String(data: data, encoding: .utf8)
    }

    private func exception(for error: URLError, requestStarted: Bool) -> ApiException {
        switch error.code {
        case .timedOut:
            return ApiException(type: requestStarted ? .receiveTimeout : .connectionTimeout, statusCode: nil, responseData: nil, message: error.localizedDescription)
        case .cancelled:
            return ApiException(type: .cancel, statusCode: nil, responseData: nil, message: error.localizedDescription)
        case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot:
            return ApiException(type: .badCertificate, statusCode: nil, responseData: nil, message: error.localizedDescription)
        case .notConnectedToInternet, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .callIsActive:
            return ApiException(type: .connectionError, statusCode: nil, responseData: nil, message: error.localizedDescription)
        default:
            return ApiException(type: .unknown, statusCode: nil, responseData: nil, message: error.localizedDescription)
        }
    }

    private static func isLoginRequest(_ path: String) -> Bool {
        let p = path.hasPrefix("/") ? path : "/" + path
        return p == "/login" || p.hasPrefix("/login/")
    }

    private func mapped(_ e: ApiException, path: String) -> ApiException {
        let message: String
        switch e.type {
        case .sendTimeout, .receiveTimeout:
            message = L10n.serverTimeout
        case .connectionError, .connectionTimeout:
            message = L10n.noInternetConnection
        default:
            if let status = e.statusCode, e.type == .badResponse {
                switch status {
                case 401: message = L10n.sessionExpired
                case 403: message = L10n.accessDenied
                case 404: message = L10n.dataNotFound
                case 500: message = L10n.serverError
                default: message = L10n.serverErrorCode("\(status)")
                }
                if status == 401, !Self.isLoginRequest(path) {
                    SessionManager.shared.handleUnauthorized()
                }
            } else {
                message = L10n.generalError
            }
        }
        return ApiException(type: e.type, statusCode: e.statusCode, responseData: e.responseData, message: message, rawData: e.rawData)
    }

    private func multipartBody(_ form: FormData, boundary: String) -> Data {
        var body = Data()
        for (name, value) in form.fields {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("content-disposition: form-data; name=\"\(browserEncode(name))\"\r\n\r\n".utf8))
            body.append(Data(value.utf8))
            body.append(Data("\r\n".utf8))
        }
        for (name, file) in form.files {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("content-disposition: form-data; name=\"\(browserEncode(name))\"; filename=\"\(browserEncode(file.filename))\"\r\n".utf8))
            body.append(Data("content-type: \(file.contentType)\r\n\r\n".utf8))
            body.append(file.data)
            body.append(Data("\r\n".utf8))
        }
        body.append(Data("--\(boundary)--\r\n".utf8))
        return body
    }

    private func browserEncode(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\r\\n|\\r|\\n", with: "%0D%0A", options: .regularExpression)
            .replacingOccurrences(of: "\"", with: "%22")
    }
}

struct QueryParams: ExpressibleByDictionaryLiteral, Sequence {
    private(set) var entries: [(key: String, value: Any?)] = []

    init() {}

    init(dictionaryLiteral elements: (String, Any?)...) {
        for (key, value) in elements { self[key] = value }
    }

    subscript(key: String) -> Any? {
        get { entries.first { $0.key == key }?.value ?? nil }
        set {
            if let index = entries.firstIndex(where: { $0.key == key }) {
                entries[index].value = newValue
            } else {
                entries.append((key, newValue))
            }
        }
    }

    var isEmpty: Bool { entries.isEmpty }

    mutating func addAll(_ other: QueryParams) {
        for (key, value) in other { self[key] = value }
    }

    func makeIterator() -> IndexingIterator<[(key: String, value: Any?)]> {
        entries.makeIterator()
    }
}

enum QueryEncoder {
    static func encode(_ map: QueryParams) -> String {
        var parts: [String] = []
        for (key, value) in map {
            encode(value, path: component(key), into: &parts)
        }
        return parts.joined(separator: "&")
    }

    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    private static func component(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: unreserved)?.replacingOccurrences(of: "%20", with: "+") ?? s
    }

    private static func encode(_ value: Any?, path: String, into parts: inout [String]) {
        let unwrapped = JsonBody.normalize(value)
        if unwrapped is NSNull {
            parts.append(path)
            return
        }
        if let list = unwrapped as? [Any] {
            for (i, item) in list.enumerated() {
                let isCollection = item is [Any] || item is [String: Any]
                encode(item, path: isCollection ? "\(path)[\(i)]" : path, into: &parts)
            }
            return
        }
        if let map = unwrapped as? [String: Any] {
            for (k, v) in map {
                encode(v, path: "\(path)[\(component(k))]", into: &parts)
            }
            return
        }
        let string = unwrapped is String ? component(unwrapped as! String) : JsonParser.dartString(unwrapped)
        if string.trimmingCharacters(in: .whitespaces).isEmpty && !(unwrapped is String) { return }
        parts.append("\(path)=\(string)")
    }
}
