import Foundation

enum AppDateFormatter {
    static var localeTag: String { L10n.localeIdentifier }

    static func toDisplay(_ isoDate: String?) -> String {
        guard let isoDate, !isoDate.isEmpty else { return "-" }
        guard let date = DateTime.tryParse(isoDate)?.toLocal() else { return isoDate }
        return DateFormat("dd MMM yyyy", localeTag).format(date)
    }

    static func toDisplayWithTime(_ isoDate: String?) -> String {
        guard let isoDate, !isoDate.isEmpty else { return "-" }
        guard let date = DateTime.tryParse(isoDate)?.toLocal() else { return isoDate }
        return DateFormat("dd MMM yyyy, HH:mm", localeTag).format(date)
    }

    static func toApi(_ date: DateTime) -> String {
        DateFormat("yyyy-MM-dd", "en_US").format(date)
    }

    static func toTime(_ isoDate: String?) -> String {
        guard let isoDate, !isoDate.isEmpty else { return "-" }
        guard let date = DateTime.tryParse(isoDate)?.toLocal() else { return isoDate }
        return DateFormat("HH:mm", "en_US").format(date)
    }

    static func fromDateTime(_ dt: DateTime) -> String {
        let hasTime = dt.hour != 0 || dt.minute != 0
        if hasTime { return DateFormat("d MMM yyyy, HH:mm", localeTag).format(dt) }
        return DateFormat("d MMM yyyy", localeTag).format(dt)
    }

    static func relativeFromDateTime(_ dt: DateTime?) -> String {
        guard let dt else { return "" }
        let diff = DateTime.now().difference(dt)
        if diff.inMinutes < 1 { return L10n.timeJustNow }
        if diff.inMinutes < 60 { return L10n.timeMinutesAgo(diff.inMinutes) }
        if diff.inHours < 24 { return L10n.timeHoursAgo(diff.inHours) }
        if diff.inDays == 1 { return L10n.yesterday }
        if diff.inDays < 7 { return L10n.timeDaysAgo(diff.inDays) }
        return DateFormat("d MMM yyyy", localeTag).format(dt)
    }

    static func relativeTime(_ isoDate: String?) -> String {
        guard let isoDate, !isoDate.isEmpty else { return "-" }
        guard let date = DateTime.tryParse(isoDate) else { return "-" }
        return relativeFromDateTime(date.toLocal())
    }
}
