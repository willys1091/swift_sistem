import Foundation

typealias JSON = [String: Any]

enum JsonParser {
    static func isBoolNumber(_ value: Any?) -> Bool {
        guard let number = value as? NSNumber else { return false }
        return CFGetTypeID(number) == CFBooleanGetTypeID()
    }

    static func isFloatingNumber(_ number: NSNumber) -> Bool {
        let type = String(cString: number.objCType)
        return type == "d" || type == "f"
    }

    static func toInt(_ value: Any?) -> Int? {
        guard let value, !(value is NSNull) else { return nil }
        if isBoolNumber(value) { return nil }
        if let number = value as? NSNumber {
            if isFloatingNumber(number) {
                let d = number.doubleValue
                guard d.isFinite else { return nil }
                return Int(d.rounded(.towardZero))
            }
            return number.intValue
        }
        if let int = value as? Int { return int }
        if let double = value as? Double { return double.isFinite ? Int(double.rounded(.towardZero)) : nil }
        if let string = value as? String { return Int(string.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    static func toBool(_ value: Any?) -> Bool? {
        guard let value, !(value is NSNull) else { return nil }
        if isBoolNumber(value), let number = value as? NSNumber { return number.boolValue }
        if let number = value as? NSNumber {
            if isFloatingNumber(number) { return nil }
            return number.intValue != 0
        }
        if let bool = value as? Bool { return bool }
        if let int = value as? Int { return int != 0 }
        if let string = value as? String {
            if string.lowercased() == "true" { return true }
            if string.lowercased() == "false" { return false }
            return Int(string.trimmingCharacters(in: .whitespacesAndNewlines)) != 0
        }
        return nil
    }

    static func toDouble(_ value: Any?) -> Double? {
        guard let value, !(value is NSNull) else { return nil }
        if isBoolNumber(value) { return nil }
        if let number = value as? NSNumber { return number.doubleValue }
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        if let string = value as? String { return Double(string.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    static func toStr(_ value: Any?) -> String? {
        guard let value, !(value is NSNull) else { return nil }
        return dartString(value)
    }

    static func dartString(_ value: Any) -> String {
        if value is NSNull { return "null" }
        if let string = value as? String { return string }
        if isBoolNumber(value), let number = value as? NSNumber { return number.boolValue ? "true" : "false" }
        if let number = value as? NSNumber {
            if isFloatingNumber(number) {
                let d = number.doubleValue
                if d.isFinite && d == d.rounded() && abs(d) < 1e15 {
                    return String(format: "%.1f", d)
                }
                return "\(d)"
            }
            return "\(number.int64Value)"
        }
        if let map = value as? [String: Any] {
            return "{" + map.map { "\($0.key): \(dartString($0.value))" }.joined(separator: ", ") + "}"
        }
        if let list = value as? [Any] {
            return "[" + list.map { dartString($0) }.joined(separator: ", ") + "]"
        }
        return "\(value)"
    }

    static func pageMeta(_ body: Any?) -> JSON {
        guard let body = body as? JSON else { return [:] }
        guard let meta = body["meta"] as? JSON else { return body }
        return meta["pagination"] as? JSON ?? meta
    }

    static func toList<T>(_ value: Any?, _ fromJson: (JSON) -> T) -> [T] {
        guard let list = value as? [Any] else { return [] }
        return list.compactMap { $0 as? JSON }.map(fromJson)
    }

    static func map(_ value: Any?) -> JSON? {
        value as? JSON
    }

    static func list(_ value: Any?) -> [Any]? {
        value as? [Any]
    }

    static func isNull(_ value: Any?) -> Bool {
        value == nil || value is NSNull
    }

    static func stripNulls(_ value: Any) -> Any {
        if let map = value as? [String: Any] {
            var result: [String: Any] = [:]
            for (key, inner) in map where !(inner is NSNull) {
                result[key] = stripNulls(inner)
            }
            return result
        }
        if let list = value as? [Any] {
            return list.map { stripNulls($0) }
        }
        return value
    }
}

func parseApiDate(_ raw: Any?) -> DateTime? {
    guard let raw, !(raw is NSNull), let parsed = DateTime.tryParse(JsonParser.dartString(raw)) else { return nil }
    return parsed.isUtc ? parsed.toLocal() : parsed
}

func parseApiDay(_ raw: Any?) -> String? {
    guard let raw, !(raw is NSNull) else { return nil }
    let text = JsonParser.dartString(raw)
    guard let parsed = DateTime.tryParse(text), parsed.isUtc else { return text }
    let d = parsed.toLocal()
    return String(format: "%04d-%02d-%02d", d.year, d.month, d.day)
}

func jsonEncode(_ value: Any?) -> String {
    let normalized = JsonBody.normalize(value)
    guard JSONSerialization.isValidJSONObject(normalized) else {
        if let string = normalized as? String {
            return "\"\(string.replacingOccurrences(of: "\"", with: "\\\""))\""
        }
        return JsonParser.dartString(normalized)
    }
    guard let data = try? JSONSerialization.data(withJSONObject: normalized, options: [.withoutEscapingSlashes]) else { return "null" }
    return String(decoding: data, as: UTF8.self)
}

func jsonDecode(_ string: String) -> Any? {
    guard let data = string.data(using: .utf8) else { return nil }
    guard let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return nil }
    return JsonParser.stripNulls(value)
}

enum JsonBody {
    static func normalize(_ value: Any?) -> Any {
        guard let value else { return NSNull() }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            guard let child = mirror.children.first else { return NSNull() }
            return normalize(child.value)
        }
        if let map = value as? [String: Any?] {
            var result: [String: Any] = [:]
            for (key, inner) in map {
                result[key] = normalize(inner)
            }
            return result
        }
        if let map = value as? [String: Any] {
            var result: [String: Any] = [:]
            for (key, inner) in map {
                result[key] = normalize(inner)
            }
            return result
        }
        if let list = value as? [Any?] {
            return list.map { normalize($0) }
        }
        if let list = value as? [Any] {
            return list.map { normalize($0) }
        }
        if let dt = value as? DateTime {
            return dt.toIso8601String()
        }
        return value
    }
}
