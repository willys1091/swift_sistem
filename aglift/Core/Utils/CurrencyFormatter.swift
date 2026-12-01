import Foundation

enum CurrencyFormatter {
    private static func grouped(_ number: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        f.decimalSeparator = ","
        f.usesGroupingSeparator = true
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        f.roundingMode = .halfUp
        return f.string(from: NSNumber(value: abs(number))) ?? "0"
    }

    static func toRupiah(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "Rp 0" }
        let number = Double(JsonParser.dartString(value).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        return (number < 0 ? "-" : "") + "Rp " + grouped(number)
    }

    static func toNumber(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "0" }
        let number = Double(JsonParser.dartString(value).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        return (number < 0 ? "-" : "") + grouped(number)
    }

    static func parse(_ value: String) -> Double? {
        let cleaned = value.replacingOccurrences(of: #"[Rp\s.,]"#, with: "", options: .regularExpression)
        return Double(cleaned)
    }
}
