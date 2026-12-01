import Foundation

struct Duration: Comparable, Hashable {
    let microseconds: Int64

    init(days: Int = 0, hours: Int = 0, minutes: Int = 0, seconds: Int = 0, milliseconds: Int = 0, microseconds: Int = 0) {
        self.microseconds = Int64(days) * 86_400_000_000
            + Int64(hours) * 3_600_000_000
            + Int64(minutes) * 60_000_000
            + Int64(seconds) * 1_000_000
            + Int64(milliseconds) * 1_000
            + Int64(microseconds)
    }

    init(rawMicroseconds: Int64) {
        microseconds = rawMicroseconds
    }

    var inDays: Int { Int(microseconds / 86_400_000_000) }
    var inHours: Int { Int(microseconds / 3_600_000_000) }
    var inMinutes: Int { Int(microseconds / 60_000_000) }
    var inSeconds: Int { Int(microseconds / 1_000_000) }
    var inMilliseconds: Int { Int(microseconds / 1_000) }
    var inMicroseconds: Int { Int(microseconds) }
    var isNegative: Bool { microseconds < 0 }
    var timeInterval: TimeInterval { Double(microseconds) / 1_000_000 }

    static let zero = Duration()

    static func < (lhs: Duration, rhs: Duration) -> Bool { lhs.microseconds < rhs.microseconds }
    static func + (lhs: Duration, rhs: Duration) -> Duration { Duration(rawMicroseconds: lhs.microseconds + rhs.microseconds) }
    static func - (lhs: Duration, rhs: Duration) -> Duration { Duration(rawMicroseconds: lhs.microseconds - rhs.microseconds) }
    static prefix func - (value: Duration) -> Duration { Duration(rawMicroseconds: -value.microseconds) }

    func abs() -> Duration { Duration(rawMicroseconds: Swift.abs(microseconds)) }
}

struct DateTime: Comparable, Hashable, CustomStringConvertible {
    let date: Date
    let isUtc: Bool

    init(date: Date, isUtc: Bool = false) {
        self.date = date
        self.isUtc = isUtc
    }

    init(_ year: Int, _ month: Int = 1, _ day: Int = 1, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0, _ millisecond: Int = 0) {
        self.init(date: DateTime.build(year, month, day, hour, minute, second, millisecond, calendar: DateTime.localCalendar), isUtc: false)
    }

    static func utc(_ year: Int, _ month: Int = 1, _ day: Int = 1, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0, _ millisecond: Int = 0) -> DateTime {
        DateTime(date: build(year, month, day, hour, minute, second, millisecond, calendar: utcCalendar), isUtc: true)
    }

    static func now() -> DateTime {
        DateTime(date: Date(), isUtc: false)
    }

    static func fromMillisecondsSinceEpoch(_ ms: Int, isUtc: Bool = false) -> DateTime {
        DateTime(date: Date(timeIntervalSince1970: Double(ms) / 1000), isUtc: isUtc)
    }

    static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static func build(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int, _ millisecond: Int, calendar: Calendar) -> Date {
        let monthIndex = month - 1
        let normalizedYear = year + Int((Double(monthIndex) / 12).rounded(.down))
        let normalizedMonth = ((monthIndex % 12) + 12) % 12 + 1
        var comps = DateComponents()
        comps.year = normalizedYear
        comps.month = normalizedMonth
        comps.day = 1
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        let base = calendar.date(from: comps) ?? Date(timeIntervalSince1970: 0)
        var offset = DateComponents()
        offset.day = day - 1
        offset.hour = hour
        offset.minute = minute
        offset.second = second
        offset.nanosecond = millisecond * 1_000_000
        return calendar.date(byAdding: offset, to: base) ?? base
    }

    private var calendar: Calendar { isUtc ? DateTime.utcCalendar : DateTime.localCalendar }

    var year: Int { calendar.component(.year, from: date) }
    var month: Int { calendar.component(.month, from: date) }
    var day: Int { calendar.component(.day, from: date) }
    var hour: Int { calendar.component(.hour, from: date) }
    var minute: Int { calendar.component(.minute, from: date) }
    var second: Int { calendar.component(.second, from: date) }
    private var subsecondMicros: Int { (calendar.component(.nanosecond, from: date) + 500) / 1_000 % 1_000_000 }
    var millisecond: Int { subsecondMicros / 1000 }
    var microsecond: Int { subsecondMicros % 1000 }
    var weekday: Int {
        let w = calendar.component(.weekday, from: date)
        return w == 1 ? 7 : w - 1
    }
    var millisecondsSinceEpoch: Int { Int((date.timeIntervalSince1970 * 1000).rounded(.down)) }
    var timeZoneOffset: Duration {
        isUtc ? .zero : Duration(seconds: TimeZone.current.secondsFromGMT(for: date))
    }

    func toLocal() -> DateTime { DateTime(date: date, isUtc: false) }
    func toUtc() -> DateTime { DateTime(date: date, isUtc: true) }

    func isAfter(_ other: DateTime) -> Bool { date > other.date }
    func isBefore(_ other: DateTime) -> Bool { date < other.date }
    func isAtSameMomentAs(_ other: DateTime) -> Bool { date == other.date }
    func compareTo(_ other: DateTime) -> Int { date < other.date ? -1 : (date > other.date ? 1 : 0) }

    func difference(_ other: DateTime) -> Duration {
        let diff = (date.timeIntervalSince1970 - other.date.timeIntervalSince1970) * 1_000_000
        return Duration(rawMicroseconds: Int64(diff.rounded(.towardZero)))
    }

    func add(_ duration: Duration) -> DateTime {
        DateTime(date: date.addingTimeInterval(duration.timeInterval), isUtc: isUtc)
    }

    func subtract(_ duration: Duration) -> DateTime {
        DateTime(date: date.addingTimeInterval(-duration.timeInterval), isUtc: isUtc)
    }

    func copyWith(year: Int? = nil, month: Int? = nil, day: Int? = nil, hour: Int? = nil, minute: Int? = nil, second: Int? = nil) -> DateTime {
        if isUtc {
            return DateTime.utc(year ?? self.year, month ?? self.month, day ?? self.day, hour ?? self.hour, minute ?? self.minute, second ?? self.second)
        }
        return DateTime(year ?? self.year, month ?? self.month, day ?? self.day, hour ?? self.hour, minute ?? self.minute, second ?? self.second)
    }

    func toIso8601String() -> String {
        let y = year
        let yearString = (y >= 0 && y <= 9999) ? String(format: "%04d", y) : String(format: "%+07d", y)
        let us = microsecond == 0 ? "" : String(format: "%03d", microsecond)
        let base = String(format: "%@-%02d-%02dT%02d:%02d:%02d.%03d", yearString, month, day, hour, minute, second, millisecond) + us
        return isUtc ? base + "Z" : base
    }

    var description: String {
        let us = microsecond == 0 ? "" : String(format: "%03d", microsecond)
        let base = String(format: "%04d-%02d-%02d %02d:%02d:%02d.%03d", year, month, day, hour, minute, second, millisecond) + us
        return isUtc ? base + "Z" : base
    }

    static func < (lhs: DateTime, rhs: DateTime) -> Bool { lhs.date < rhs.date }

    static func == (lhs: DateTime, rhs: DateTime) -> Bool {
        lhs.date == rhs.date && lhs.isUtc == rhs.isUtc
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(date)
        hasher.combine(isUtc)
    }

    private static let parseRegex = try! NSRegularExpression(
        pattern: #"^([+-]?\d{4,6})-?(\d\d)-?(\d\d)(?:[ T](\d\d)(?::?(\d\d)(?::?(\d\d)(?:[.,](\d+))?)?)?( ?[zZ]| ?([-+])(\d\d)(?::?(\d\d))?)?)?$"#
    )

    static func tryParse(_ formattedString: String?) -> DateTime? {
        guard let formattedString else { return nil }
        let s = formattedString
        let range = NSRange(s.startIndex..., in: s)
        guard let m = parseRegex.firstMatch(in: s, range: range) else { return nil }
        func group(_ i: Int) -> String? {
            let r = m.range(at: i)
            guard r.location != NSNotFound, let rr = Range(r, in: s) else { return nil }
            return String(s[rr])
        }
        guard let year = group(1).flatMap({ Int($0) }),
              let month = group(2).flatMap({ Int($0) }),
              let day = group(3).flatMap({ Int($0) }) else { return nil }
        let hour = group(4).flatMap { Int($0) } ?? 0
        let minute = group(5).flatMap { Int($0) } ?? 0
        let second = group(6).flatMap { Int($0) } ?? 0
        var micro = 0
        if let fraction = group(7) {
            let digits = String(fraction.prefix(6)).padding(toLength: 6, withPad: "0", startingAt: 0)
            micro = Int(digits) ?? 0
        }
        if month < 1 || month > 12 { return nil }
        let isUtc = group(8) != nil
        var date: Date
        if isUtc {
            date = build(year, month, day, hour, minute, second, 0, calendar: utcCalendar)
            if let sign = group(9) {
                let hourOffset = group(10).flatMap { Int($0) } ?? 0
                let minuteOffset = group(11).flatMap { Int($0) } ?? 0
                let total = Double(hourOffset * 3600 + minuteOffset * 60)
                date = date.addingTimeInterval(sign == "-" ? total : -total)
            }
        } else {
            date = build(year, month, day, hour, minute, second, 0, calendar: localCalendar)
        }
        date = date.addingTimeInterval(Double(micro) / 1_000_000)
        return DateTime(date: date, isUtc: isUtc)
    }

    static func parse(_ formattedString: String) throws -> DateTime {
        guard let value = tryParse(formattedString) else {
            throw FormatException(message: "Invalid date format", source: formattedString)
        }
        return value
    }
}

struct FormatException: Error, CustomStringConvertible {
    let message: String
    let source: String?

    var description: String { "FormatException: \(message)\(source.map { " \($0)" } ?? "")" }
}
