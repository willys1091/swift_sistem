import Foundation

struct EmailModel: Identifiable, Hashable {
    let id: String
    let fromName: String
    let fromEmail: String
    let subject: String
    let preview: String
    let body: String
    let receivedAt: DateTime
    let isRead: Bool
    let attachments: [String]

    init(
        id: String,
        fromName: String,
        fromEmail: String,
        subject: String,
        preview: String,
        body: String,
        receivedAt: DateTime,
        isRead: Bool = false,
        attachments: [String] = []
    ) {
        self.id = id
        self.fromName = fromName
        self.fromEmail = fromEmail
        self.subject = subject
        self.preview = preview
        self.body = body
        self.receivedAt = receivedAt
        self.isRead = isRead
        self.attachments = attachments
    }

    func copyWith(isRead: Bool? = nil) -> EmailModel {
        EmailModel(
            id: id,
            fromName: fromName,
            fromEmail: fromEmail,
            subject: subject,
            preview: preview,
            body: body,
            receivedAt: receivedAt,
            isRead: isRead ?? self.isRead,
            attachments: attachments
        )
    }
}
