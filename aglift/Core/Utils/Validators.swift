import Foundation

enum Validators {
    static func required(_ value: String?, _ fieldName: String? = nil) -> String? {
        if value == nil || value!.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(fieldName ?? "Field") tidak boleh kosong"
        }
        return nil
    }

    static func email(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return "Email tidak boleh kosong" }
        if value.range(of: #"^[A-Za-z0-9_\-.]+@([A-Za-z0-9_-]+\.)+[A-Za-z0-9_-]{2,4}\z"#, options: .regularExpression) == nil {
            return "Format email tidak valid"
        }
        return nil
    }

    static func password(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return "Password tidak boleh kosong" }
        if value.utf16.count < 8 { return "Password minimal 8 karakter" }
        return nil
    }

    static func phone(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return "Nomor telepon tidak boleh kosong" }
        let cleaned = value.replacingOccurrences(of: #"[\s-]"#, with: "", options: .regularExpression)
        if cleaned.range(of: #"^(\+62|62|0)8[1-9][0-9]{6,10}\z"#, options: .regularExpression) == nil {
            return "Format nomor telepon tidak valid"
        }
        return nil
    }

    static func minLength(_ value: String?, _ min: Int) -> String? {
        if value == nil || value!.utf16.count < min { return "Minimal \(min) karakter" }
        return nil
    }

    static func maxLength(_ value: String?, _ max: Int) -> String? {
        if let value, value.utf16.count > max { return "Maksimal \(max) karakter" }
        return nil
    }
}
