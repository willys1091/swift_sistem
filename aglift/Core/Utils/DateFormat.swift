import Foundation

struct DateFormat {
    let pattern: String
    let locale: String?

    init(_ pattern: String, _ locale: String? = nil) {
        self.pattern = pattern
        self.locale = locale
    }

    private static var cache: [String: DateFormatter] = [:]

    private func formatter(utc: Bool) -> DateFormatter {
        let localeId = locale ?? L10n.localeIdentifier
        let key = "\(pattern)|\(localeId)|\(utc)|\(TimeZone.current.identifier)"
        if let cached = DateFormat.cache[key] { return cached }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: localeId.replacingOccurrences(of: "-", with: "_"))
        f.timeZone = utc ? TimeZone(identifier: "UTC") : .current
        f.dateFormat = pattern
        DateFormat.cache[key] = f
        return f
    }

    func format(_ dateTime: DateTime) -> String {
        formatter(utc: dateTime.isUtc).string(from: dateTime.date)
    }

    func format(_ date: Date) -> String {
        formatter(utc: false).string(from: date)
    }

    func parse(_ string: String) throws -> DateTime {
        guard let date = formatter(utc: false).date(from: string) else {
            throw FormatException(message: "Trying to read \(pattern) from \(string)", source: string)
        }
        return DateTime(date: date, isUtc: false)
    }

    func tryParse(_ string: String) -> DateTime? {
        try? parse(string)
    }
}
