import Foundation

extension String {
    var capitalize: String {
        guard let first else { return self }
        return String(first).uppercased() + dropFirst().lowercased()
    }

    var titleCase: String {
        components(separatedBy: " ").map { $0.capitalize }.joined(separator: " ")
    }

    var isValidEmail: Bool {
        range(of: #"^[\w\-.]+@([\w-]+\.)+[\w-]{2,4}$"#, options: .regularExpression) != nil
    }

    var initials: String {
        let parts = trimmingCharacters(in: .whitespaces).components(separatedBy: " ").filter { !$0.isEmpty }
        if parts.isEmpty { return "" }
        if parts.count == 1 { return String(parts[0].prefix(1)).uppercased() }
        return (String(parts[0].prefix(1)) + String(parts[parts.count - 1].prefix(1))).uppercased()
    }

    func truncate(_ maxLength: Int) -> String {
        if count <= maxLength { return self }
        return String(prefix(maxLength)) + "..."
    }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var isNotEmpty: Bool { !isEmpty }

    func substring(_ start: Int, _ end: Int? = nil) -> String {
        let chars = Array(self)
        let s = max(0, min(start, chars.count))
        let e = max(s, min(end ?? chars.count, chars.count))
        return String(chars[s..<e])
    }

    subscript(_ index: Int) -> String {
        let chars = Array(self)
        guard index >= 0 && index < chars.count else { return "" }
        return String(chars[index])
    }
}

extension Optional where Wrapped == String {
    var isNullOrEmpty: Bool { self?.isEmpty ?? true }
    var orDash: String { (self == nil || self!.isEmpty) ? "-" : self! }
}

extension Array {
    var firstOrNull: Element? { first }
    var lastOrNull: Element? { last }
    var isNotEmpty: Bool { !isEmpty }

    func elementAtOrNull(_ index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension Comparable {
    func clamp(_ lower: Self, _ upper: Self) -> Self {
        Swift.min(Swift.max(self, lower), upper)
    }
}
