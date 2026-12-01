import Foundation

struct EntityModel: Identifiable, Equatable {
    let id: Int
    let companyId: Int?
    let userName: String
    let userEmail: String?
    let department: String?
    let companyName: String
    let appName: String

    static func fromJson(_ json: JSON) -> EntityModel {
        let company = json["company"] as? JSON ?? [:]
        return EntityModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            companyId: JsonParser.toInt(json["company_id"]),
            userName: JsonParser.toStr(json["name"]) ?? "",
            userEmail: JsonParser.toStr(json["email"]),
            department: JsonParser.toStr(json["department"] ?? json["division"] ?? json["job_title"]),
            companyName: JsonParser.toStr(company["company_name"]) ?? "",
            appName: JsonParser.toStr(company["app_name"]) ?? ""
        )
    }

    static func fromStorage(_ json: JSON) -> EntityModel {
        EntityModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            companyId: JsonParser.toInt(json["companyId"]),
            userName: JsonParser.toStr(json["userName"]) ?? "",
            userEmail: JsonParser.toStr(json["userEmail"]),
            department: JsonParser.toStr(json["department"]),
            companyName: JsonParser.toStr(json["companyName"]) ?? "",
            appName: JsonParser.toStr(json["appName"]) ?? ""
        )
    }

    func copyWith(userName: String? = nil, userEmail: String? = nil, department: String? = nil) -> EntityModel {
        EntityModel(
            id: id,
            companyId: companyId,
            userName: userName ?? self.userName,
            userEmail: userEmail ?? self.userEmail,
            department: department ?? self.department,
            companyName: companyName,
            appName: appName
        )
    }

    func toJson() -> JSON {
        JsonBody.normalize([
            "id": id,
            "companyId": companyId,
            "userName": userName,
            "userEmail": userEmail,
            "department": department,
            "companyName": companyName,
            "appName": appName,
        ] as [String: Any?]) as? JSON ?? [:]
    }
}
