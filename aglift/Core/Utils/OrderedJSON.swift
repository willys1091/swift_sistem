import Foundation

indirect enum OrderedJSONNode {
    case object([(String, OrderedJSONNode)])
    case array([OrderedJSONNode])
    case scalar

    func node(at path: [String]) -> OrderedJSONNode? {
        guard let first = path.first else { return self }
        switch self {
        case .object(let pairs):
            guard let child = pairs.first(where: { $0.0 == first })?.1 else { return nil }
            return child.node(at: Array(path.dropFirst()))
        case .array(let items):
            guard let index = Int(first), items.indices.contains(index) else { return nil }
            return items[index].node(at: Array(path.dropFirst()))
        case .scalar:
            return nil
        }
    }

    var keys: [String]? {
        if case .object(let pairs) = self { return pairs.map(\.0) }
        return nil
    }
}

enum OrderedJSON {
    static func parse(_ data: Data) -> OrderedJSONNode? {
        var parser = Parser(bytes: [UInt8](data))
        return parser.parseValue()
    }

    static func keys(in data: Data?, at path: [String]) -> [String]? {
        guard let data, let root = parse(data) else { return nil }
        return root.node(at: path)?.keys
    }

    private struct Parser {
        let bytes: [UInt8]
        var i = 0

        init(bytes: [UInt8]) {
            self.bytes = bytes
        }

        mutating func skipWhitespace() {
            while i < bytes.count, bytes[i] == 0x20 || bytes[i] == 0x0A || bytes[i] == 0x0D || bytes[i] == 0x09 { i += 1 }
        }

        mutating func parseValue() -> OrderedJSONNode? {
            skipWhitespace()
            guard i < bytes.count else { return nil }
            switch bytes[i] {
            case UInt8(ascii: "{"): return parseObject()
            case UInt8(ascii: "["): return parseArray()
            case UInt8(ascii: "\""): return parseString() == nil ? nil : .scalar
            default:
                while i < bytes.count, ![UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "]")].contains(bytes[i]) { i += 1 }
                return .scalar
            }
        }

        mutating func parseObject() -> OrderedJSONNode? {
            i += 1
            var pairs: [(String, OrderedJSONNode)] = []
            skipWhitespace()
            if i < bytes.count, bytes[i] == UInt8(ascii: "}") { i += 1; return .object(pairs) }
            while i < bytes.count {
                skipWhitespace()
                guard let key = parseString() else { return nil }
                skipWhitespace()
                guard i < bytes.count, bytes[i] == UInt8(ascii: ":") else { return nil }
                i += 1
                guard let value = parseValue() else { return nil }
                pairs.append((key, value))
                skipWhitespace()
                guard i < bytes.count else { return nil }
                if bytes[i] == UInt8(ascii: ",") { i += 1; continue }
                if bytes[i] == UInt8(ascii: "}") { i += 1; return .object(pairs) }
                return nil
            }
            return nil
        }

        mutating func parseArray() -> OrderedJSONNode? {
            i += 1
            var items: [OrderedJSONNode] = []
            skipWhitespace()
            if i < bytes.count, bytes[i] == UInt8(ascii: "]") { i += 1; return .array(items) }
            while i < bytes.count {
                guard let value = parseValue() else { return nil }
                items.append(value)
                skipWhitespace()
                guard i < bytes.count else { return nil }
                if bytes[i] == UInt8(ascii: ",") { i += 1; continue }
                if bytes[i] == UInt8(ascii: "]") { i += 1; return .array(items) }
                return nil
            }
            return nil
        }

        mutating func parseString() -> String? {
            guard i < bytes.count, bytes[i] == UInt8(ascii: "\"") else { return nil }
            let start = i
            i += 1
            while i < bytes.count {
                if bytes[i] == UInt8(ascii: "\\") { i += 2; continue }
                if bytes[i] == UInt8(ascii: "\"") { break }
                i += 1
            }
            guard i < bytes.count else { return nil }
            i += 1
            let slice = Data(bytes[start..<i])
            return (try? JSONSerialization.jsonObject(with: slice, options: [.fragmentsAllowed])) as? String
        }
    }
}

extension JsonParser {
    static func orderedEntries(_ map: JSON, keyOrder: [String]?) -> [(key: String, value: Any)] {
        guard let keyOrder else {
            return map.keys.sorted().map { ($0, map[$0]!) }
        }
        var result: [(key: String, value: Any)] = []
        var seen = Set<String>()
        for key in keyOrder where !seen.contains(key) {
            seen.insert(key)
            if let value = map[key] { result.append((key, value)) }
        }
        for key in map.keys.sorted() where !seen.contains(key) {
            result.append((key, map[key]!))
        }
        return result
    }
}
