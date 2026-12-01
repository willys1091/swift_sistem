import Foundation

struct TaskCommentModel: Identifiable, Hashable {
    let id: Int
    let comment: String
    let userId: Int?
    let userName: String?
    let userAvatar: String?
    let createdAt: DateTime?
    let updatedAt: DateTime?
    let likeCount: Int
    let dislikeCount: Int
    let userReaction: String?

    init(
        id: Int,
        comment: String,
        userId: Int? = nil,
        userName: String? = nil,
        userAvatar: String? = nil,
        createdAt: DateTime? = nil,
        updatedAt: DateTime? = nil,
        likeCount: Int = 0,
        dislikeCount: Int = 0,
        userReaction: String? = nil
    ) {
        self.id = id
        self.comment = comment
        self.userId = userId
        self.userName = userName
        self.userAvatar = userAvatar
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.likeCount = likeCount
        self.dislikeCount = dislikeCount
        self.userReaction = userReaction
    }

    static func fromJson(_ json: JSON) -> TaskCommentModel {
        let user = json["user"] as? JSON ?? [:]

        return TaskCommentModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            comment: JsonParser.toStr(json["comment"]) ?? "",
            userId: JsonParser.toInt(json["user_id"] ?? user["id"]),
            userName: JsonParser.toStr(user["name"]),
            userAvatar: JsonParser.toStr(user["image"] ?? user["avatar"] ?? user["profile_image"]),
            createdAt: json["created_at"] != nil ? DateTime.tryParse(JsonParser.toStr(json["created_at"]))?.toLocal() : nil,
            updatedAt: json["updated_at"] != nil ? DateTime.tryParse(JsonParser.toStr(json["updated_at"]))?.toLocal() : nil,
            likeCount: JsonParser.toInt(json["like_count"]) ?? 0,
            dislikeCount: JsonParser.toInt(json["dislike_count"]) ?? 0,
            userReaction: JsonParser.toStr(json["user_reaction"])
        )
    }

    func copyWith(
        comment: String? = nil,
        likeCount: Int? = nil,
        dislikeCount: Int? = nil,
        userReaction: (() -> String?)? = nil
    ) -> TaskCommentModel {
        TaskCommentModel(
            id: id,
            comment: comment ?? self.comment,
            userId: userId,
            userName: userName,
            userAvatar: userAvatar,
            createdAt: createdAt,
            updatedAt: updatedAt,
            likeCount: likeCount ?? self.likeCount,
            dislikeCount: dislikeCount ?? self.dislikeCount,
            userReaction: userReaction != nil ? userReaction!() : self.userReaction
        )
    }
}
