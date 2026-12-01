import Foundation

struct AuthResponse {
    let status: String?
    let message: String?
    let payload: AuthPayload?

    static func fromJson(_ json: JSON) -> AuthResponse {
        let data = json["data"] as? JSON
        let token = JsonParser.toStr(json["token"]) ?? JsonParser.toStr(data?["token"])
        let userData = (data?["user"] as? JSON) ?? data
        var payload: AuthPayload?
        if let token, let userData {
            var merged = userData
            merged["token"] = token
            payload = AuthPayload.fromJson(merged)
        }
        return AuthResponse(
            status: JsonParser.toStr(json["status"]),
            message: JsonParser.toStr(json["message"]),
            payload: payload
        )
    }
}

struct AuthPayload {
    let id: Int?
    let name: String?
    let email: String?
    let token: String?
    let role: String?

    static func fromJson(_ json: JSON) -> AuthPayload {
        AuthPayload(
            id: JsonParser.toInt(json["id"]),
            name: JsonParser.toStr(json["name"]),
            email: JsonParser.toStr(json["email"]),
            token: JsonParser.toStr(json["token"]),
            role: JsonParser.toStr(json["role"])
        )
    }

    func toJson() -> [String: Any?] {
        ["id": id, "name": name, "email": email, "token": token, "role": role]
    }
}
