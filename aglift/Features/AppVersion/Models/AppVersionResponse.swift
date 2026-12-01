import Foundation

struct AppVersionResponse {
    let code: Int?
    let message: String?
    let payload: AppVersionPayload?

    static func fromJson(_ json: JSON) -> AppVersionResponse {
        let data = json["data"] as? JSON ?? json["payload"] as? JSON
        return AppVersionResponse(
            code: JsonParser.toInt(json["status_code"] ?? json["code"]),
            message: JsonParser.toStr(json["message"]),
            payload: data.map(AppVersionPayload.fromJson)
        )
    }
}

struct AppVersionPayload: Equatable {
    let latestVersion: String
    let androidUrl: String
    let iosUrl: String
    let notes: String

    static let isIOS = true

    var storeUrl: String { Self.isIOS ? iosUrl : androidUrl }

    static func fromJson(_ json: JSON) -> AppVersionPayload {
        let platformSuffix = isIOS ? "ios" : "android"

        return AppVersionPayload(
            latestVersion: (JsonParser.toStr(json["latest_version_\(platformSuffix)"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            androidUrl: JsonParser.toStr(json["android_url"]) ?? "",
            iosUrl: JsonParser.toStr(json["ios_url"]) ?? "",
            notes: JsonParser.toStr(json["notes"]) ?? ""
        )
    }
}

struct UpdateDecision {
    let forceUpdate: Bool
    let currentVersion: String
    var payload: AppVersionPayload? = nil

    static let none = UpdateDecision(forceUpdate: false, currentVersion: "")
}
