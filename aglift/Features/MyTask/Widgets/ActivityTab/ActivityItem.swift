import Foundation

struct ActivityItem: Hashable {
    let id: Int
    let isComment: Bool
    let userId: Int?
    let userName: String?
    let content: String
    let createdAt: DateTime?
    let updatedAt: DateTime?
    let likeCount: Int
    let dislikeCount: Int
    let userReaction: String?

    init(
        id: Int,
        isComment: Bool,
        userId: Int? = nil,
        userName: String?,
        content: String,
        createdAt: DateTime?,
        updatedAt: DateTime? = nil,
        likeCount: Int = 0,
        dislikeCount: Int = 0,
        userReaction: String? = nil
    ) {
        self.id = id
        self.isComment = isComment
        self.userId = userId
        self.userName = userName
        self.content = content
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.likeCount = likeCount
        self.dislikeCount = dislikeCount
        self.userReaction = userReaction
    }

    var isEdited: Bool {
        guard let updatedAt, let createdAt else { return false }
        return updatedAt.isAfter(createdAt.add(Duration(seconds: 30)))
    }

    static func fromComment(_ c: TaskCommentModel) -> ActivityItem {
        ActivityItem(
            id: c.id,
            isComment: true,
            userId: c.userId,
            userName: c.userName,
            content: c.comment,
            createdAt: c.createdAt,
            updatedAt: c.updatedAt,
            likeCount: c.likeCount,
            dislikeCount: c.dislikeCount,
            userReaction: c.userReaction
        )
    }

    static func fromNote(_ n: TaskNoteModel) -> ActivityItem {
        ActivityItem(
            id: n.id,
            isComment: false,
            userId: n.userId,
            userName: n.userName,
            content: n.note,
            createdAt: n.createdAt,
            updatedAt: n.updatedAt
        )
    }
}
