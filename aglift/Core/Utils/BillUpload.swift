import Foundation

struct BillUpload: Hashable {
    let path: String
    let name: String
    let size: Int
}

let kBillMaxBytes = 10 * 1024 * 1024
let kBillMaxLabel = "10 MB"

let kBillImageExtensions: Set<String> = ["jpg", "jpeg", "png", "gif", "webp", "bmp", "heic", "heif"]
let kBillExtensions: [String] = ["jpg", "jpeg", "png", "gif", "webp", "bmp", "heic", "heif", "pdf", "doc", "docx", "xls", "xlsx"]

enum BillFileIssue {
    case unsupported, tooLarge
}

func billExtension(_ nameOrUrl: String) -> String {
    var name = nameOrUrl.components(separatedBy: "?").first ?? ""
    name = name.components(separatedBy: "#").first ?? ""
    name = name.components(separatedBy: "/").last ?? ""
    guard let dot = name.lastIndex(of: "."), name.index(after: dot) != name.endIndex else { return "" }
    return String(name[name.index(after: dot)...]).lowercased()
}

func checkBillFile(_ name: String, _ size: Int) -> BillFileIssue? {
    if !kBillExtensions.contains(billExtension(name)) { return .unsupported }
    if size > kBillMaxBytes { return .tooLarge }
    return nil
}

func billFileIssueMessage(_ issue: BillFileIssue) -> String {
    switch issue {
    case .unsupported: return L10n.financeBillUnsupported
    case .tooLarge: return L10n.financeBillTooLarge(kBillMaxLabel)
    }
}

private func billToStringAsFixed(_ value: Double, _ fractionDigits: Int) -> String {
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

func formatBillSize(_ bytes: Int) -> String {
    if bytes < 1024 { return "\(bytes) B" }
    if bytes < 1024 * 1024 { return "\(billToStringAsFixed(Double(bytes) / 1024, 0)) KB" }
    return "\(billToStringAsFixed(Double(bytes) / (1024 * 1024), 1)) MB"
}

func billFormData(_ fields: [String: Any?], _ bill: BillUpload) throws -> FormData {
    var form = FormData()
    for (key, raw) in fields {
        let value = JsonBody.normalize(raw)
        if value is NSNull { continue }
        if JsonParser.isBoolNumber(value) {
            form.fields.append((key, (value as? NSNumber)?.boolValue == true ? "1" : "0"))
        } else {
            form.fields.append((key, JsonParser.dartString(value)))
        }
    }
    form.files.append(("bill", try MultipartFile.fromFile(bill.path, filename: bill.name)))
    return form
}

func billRequestError(_ error: Error) -> String? {
    guard let e = error as? ApiException else { return nil }
    let status = e.statusCode
    if status == 413 { return billFileIssueMessage(.tooLarge) }
    if status == 503 { return L10n.financeBillStorageDown }
    let errors = e.responseMap?["errors"] as? JSON
    let bill = errors?["bill"]
    if let list = bill as? [Any], let first = list.first { return JsonParser.dartString(first) }
    if let text = bill as? String, !text.isEmpty { return text }
    return nil
}

func billErrorMessage(_ error: Error) -> String {
    if let e = error as? ApiException, e.statusCode == 404 { return L10n.financeBillUnavailable }
    if let known = billRequestError(error) { return known }
    if let e = error as? ApiException, e.statusCode != nil, let message = e.responseMap?["message"] as? String, !message.isEmpty {
        return message
    }
    return L10n.financeBillUploadFailed
}
