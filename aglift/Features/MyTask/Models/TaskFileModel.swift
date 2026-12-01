import Foundation

struct TaskFileUploaderModel: Identifiable, Hashable {
    let id: Int
    let name: String

    init(id: Int, name: String) {
        self.id = id
        self.name = name
    }

    static func fromJson(_ json: JSON) -> TaskFileUploaderModel {
        TaskFileUploaderModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            name: json["name"] as? String ?? ""
        )
    }

    var initials: String {
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: " ")
        if parts.count >= 2 { return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased() }
        return !name.isEmpty ? String(name.prefix(1)).uppercased() : "?"
    }
}

struct TaskFileModel: Identifiable, Hashable {
    let id: Int
    let filename: String
    let hashname: String?
    let size: String?
    let description: String?
    let status: String?
    let fileUrl: String?
    let externalLink: String?
    let externalLinkName: String?
    let uploadedBy: TaskFileUploaderModel?
    let createdAt: DateTime?

    init(
        id: Int,
        filename: String,
        hashname: String? = nil,
        size: String? = nil,
        description: String? = nil,
        status: String? = nil,
        fileUrl: String? = nil,
        externalLink: String? = nil,
        externalLinkName: String? = nil,
        uploadedBy: TaskFileUploaderModel? = nil,
        createdAt: DateTime? = nil
    ) {
        self.id = id
        self.filename = filename
        self.hashname = hashname
        self.size = size
        self.description = description
        self.status = status
        self.fileUrl = fileUrl
        self.externalLink = externalLink
        self.externalLinkName = externalLinkName
        self.uploadedBy = uploadedBy
        self.createdAt = createdAt
    }

    var isExternalLink: Bool { externalLink != nil && !externalLink!.isEmpty }

    var isSuccess: Bool { status == nil || status == "success" }
    var isQueued: Bool { status == "queued" || status == "processing" || status == "pending" }
    var isFailed: Bool {
        status == "failed" ||
            status == "permanently_failed" ||
            status == "failed_upload" ||
            status == "failed_generate_link"
    }

    var isOpenable: Bool { isSuccess && (isExternalLink || fileUrl != nil) }

    private static let imageExts: Set<String> = ["jpg", "jpeg", "png", "gif", "webp"]
    var isImage: Bool { isSuccess && fileUrl != nil && TaskFileModel.imageExts.contains(fileExtension) }

    var displayName: String { (isExternalLink && fileUrl == nil) ? (externalLinkName ?? filename) : filename }

    var fileExtension: String {
        let name = filename.lowercased()
        guard let dot = name.range(of: ".", options: .backwards) else { return "" }
        return String(name[dot.upperBound...])
    }

    var displaySize: String {
        guard let size, !size.isEmpty else { return "" }
        guard let bytes = JsonParser.toInt(size) else { return size }
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return "\(TaskFileModel.toStringAsFixed(Double(bytes) / 1024, 1)) KB" }
        if bytes < 1024 * 1024 * 1024 {
            return "\(TaskFileModel.toStringAsFixed(Double(bytes) / (1024 * 1024), 1)) MB"
        }
        return "\(TaskFileModel.toStringAsFixed(Double(bytes) / (1024 * 1024 * 1024), 1)) GB"
    }

    private static func toStringAsFixed(_ value: Double, _ fractionDigits: Int) -> String {
        let exact = String(format: "%.80f", value)
        if let dot = exact.firstIndex(of: ".") {
            let rest = exact[exact.index(after: dot)...].dropFirst(fractionDigits)
            if rest.first == "5" && rest.dropFirst().allSatisfy({ $0 == "0" }) {
                let half = pow(10.0, Double(-fractionDigits)) / 2
                return String(format: "%.\(fractionDigits)f", value < 0 ? value - half : value + half)
            }
        }
        return String(format: "%.\(fractionDigits)f", value)
    }

    static func fromJson(_ json: JSON) -> TaskFileModel {
        var uploader: TaskFileUploaderModel?
        if let uploadedBy = json["uploaded_by"] as? JSON {
            uploader = TaskFileUploaderModel.fromJson(uploadedBy)
        }
        return TaskFileModel(
            id: JsonParser.toInt(json["id"]) ?? 0,
            filename: json["filename"] as? String ?? "",
            hashname: json["hashname"] as? String,
            size: JsonParser.toStr(json["size"]),
            description: json["description"] as? String,
            status: json["status"] as? String,
            fileUrl: json["file_url"] as? String,
            externalLink: json["external_link"] as? String,
            externalLinkName: json["external_link_name"] as? String,
            uploadedBy: uploader,
            createdAt: (json["created_at"] as? String).flatMap { DateTime.tryParse($0)?.toLocal() }
        )
    }
}
