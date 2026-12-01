import SwiftUI

struct HtmlRun: Equatable {
    var text: String
    var bold = false
    var italic = false
    var underline = false
    var strike = false
    var scale: CGFloat = 1
    var href: String?

    func sameStyle(_ o: HtmlRun) -> Bool {
        bold == o.bold && italic == o.italic && underline == o.underline && strike == o.strike && scale == o.scale && href == o.href
    }
}

private let htmlEntities: [String: String] = [
    "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00a0}", "ldquo": "\u{201c}", "rdquo": "\u{201d}",
    "lsquo": "\u{2018}", "rsquo": "\u{2019}", "hellip": "\u{2026}", "mdash": "\u{2014}", "ndash": "\u{2013}", "bull": "\u{2022}",
    "middot": "\u{00b7}", "copy": "\u{00a9}", "reg": "\u{00ae}", "trade": "\u{2122}", "laquo": "\u{00ab}", "raquo": "\u{00bb}", "times": "\u{00d7}",
]

private let htmlToken = try! NSRegularExpression(pattern: "<!--[\\s\\S]*?-->|<(/?)([a-zA-Z][a-zA-Z0-9]*)([^>]*)>|[^<]+|<")
private let htmlEntity = try! NSRegularExpression(pattern: "&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);")
private let htmlSpace = try! NSRegularExpression(pattern: "[ \\t\\r\\n\\f]+")
private let htmlHref = try! NSRegularExpression(pattern: "href\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", options: .caseInsensitive)
private let htmlDataList = try! NSRegularExpression(pattern: "data-list\\s*=\\s*[\"']?([a-z]+)", options: .caseInsensitive)
private let htmlTagProbe = try! NSRegularExpression(pattern: "</?[a-zA-Z][a-zA-Z0-9]*[^>]*>")
private let htmlBlocks: Set<String> = ["p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "li", "blockquote", "pre", "tr", "ul", "ol", "table"]
private let htmlHeadingScale: [String: CGFloat] = ["h1": 1.4, "h2": 1.25, "h3": 1.15, "h4": 1.05, "h5": 1.0, "h6": 1.0]

private func htmlGroup(_ m: NSTextCheckingResult, _ i: Int, in s: NSString) -> String? {
    let r = m.range(at: i)
    return r.location == NSNotFound ? nil : s.substring(with: r)
}

private func htmlDecode(_ text: String) -> String {
    let ns = text as NSString
    var out = ""
    var cursor = 0
    for m in htmlEntity.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
        out += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
        let code = ns.substring(with: m.range(at: 1))
        let whole = ns.substring(with: m.range)
        if code.hasPrefix("#x") || code.hasPrefix("#X") {
            if let v = UInt32(code.dropFirst(2), radix: 16), let scalar = Unicode.Scalar(v) { out += String(Character(scalar)) } else { out += whole }
        } else if code.hasPrefix("#") {
            if let v = UInt32(code.dropFirst()), let scalar = Unicode.Scalar(v) { out += String(Character(scalar)) } else { out += whole }
        } else {
            out += htmlEntities[code.lowercased()] ?? whole
        }
        cursor = m.range.location + m.range.length
    }
    out += ns.substring(from: cursor)
    return out
}

func looksLikeHtml(_ text: String) -> Bool {
    text.contains("<") && htmlTagProbe.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
}

func parseHtmlRuns(_ html: String) -> [HtmlRun] {
    if !looksLikeHtml(html) {
        let plain = htmlDecode(html).replacingOccurrences(of: "\u{feff}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.isEmpty ? [] : [HtmlRun(text: plain)]
    }
    var runs: [HtmlRun] = []
    var bold = 0, italic = 0, underline = 0, strike = 0
    var scales: [CGFloat] = []
    var hrefs: [String?] = []
    var lists: [(ordered: Bool, count: Int)] = []

    func tail() -> String { runs.last?.text ?? "" }
    func atLineStart() -> Bool { runs.isEmpty || tail().hasSuffix("\n") }

    func emit(_ text: String) {
        if text.isEmpty { return }
        let run = HtmlRun(
            text: text,
            bold: bold > 0,
            italic: italic > 0,
            underline: underline > 0 || hrefs.contains { $0 != nil },
            strike: strike > 0,
            scale: scales.last ?? 1,
            href: hrefs.last { $0 != nil } ?? nil
        )
        if let last = runs.last, last.sameStyle(run) {
            runs[runs.count - 1].text += text
        } else {
            runs.append(run)
        }
    }

    func trimLineEnd() {
        while let last = runs.last {
            var trimmed = last.text
            while trimmed.hasSuffix(" ") { trimmed.removeLast() }
            if trimmed == last.text { return }
            runs.removeLast()
            if !trimmed.isEmpty {
                var copy = last
                copy.text = trimmed
                runs.append(copy)
                return
            }
        }
    }

    func newline() {
        trimLineEnd()
        if !runs.isEmpty && !tail().hasSuffix("\n") { emit("\n") }
    }

    let ns = html as NSString
    for m in htmlToken.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
        let token = ns.substring(with: m.range)
        if token.hasPrefix("<!--") { continue }
        guard let rawName = htmlGroup(m, 2, in: ns) else {
            var text = htmlDecode(token)
                .replacingOccurrences(of: "\u{feff}", with: "")
                .replacingOccurrences(of: "\u{200b}", with: "")
            text = htmlSpace.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: " ")
            if atLineStart() {
                while text.hasPrefix(" ") || text.hasPrefix("\t") { text.removeFirst() }
            }
            if !text.isEmpty && tail().hasSuffix(" ") && text.hasPrefix(" ") { text.removeFirst() }
            emit(text)
            continue
        }
        let name = rawName.lowercased()
        let closing = htmlGroup(m, 1, in: ns) == "/"
        let attrs = htmlGroup(m, 3, in: ns) ?? ""
        let attrsNs = attrs as NSString
        if name == "br" {
            trimLineEnd()
            emit("\n")
            continue
        }
        if htmlBlocks.contains(name) { newline() }
        switch name {
        case "strong", "b":
            bold += closing ? -1 : 1
        case "em", "i":
            italic += closing ? -1 : 1
        case "u", "ins":
            underline += closing ? -1 : 1
        case "s", "strike", "del":
            strike += closing ? -1 : 1
        case "small":
            if closing {
                if !scales.isEmpty { scales.removeLast() }
            } else {
                scales.append((scales.last ?? 1) * 0.85)
            }
        case "h1", "h2", "h3", "h4", "h5", "h6":
            bold += closing ? -1 : 1
            if closing {
                if !scales.isEmpty { scales.removeLast() }
            } else {
                scales.append(htmlHeadingScale[name] ?? 1)
            }
        case "a":
            if closing {
                if !hrefs.isEmpty { hrefs.removeLast() }
            } else if let h = htmlHref.firstMatch(in: attrs, range: NSRange(location: 0, length: attrsNs.length)) {
                hrefs.append(htmlDecode(htmlGroup(h, 2, in: attrsNs) ?? htmlGroup(h, 3, in: attrsNs) ?? htmlGroup(h, 4, in: attrsNs) ?? ""))
            } else {
                hrefs.append(nil)
            }
        case "ul", "ol":
            if closing {
                if !lists.isEmpty { lists.removeLast() }
            } else {
                lists.append((ordered: name == "ol", count: 0))
            }
        case "li":
            if !closing {
                let kind = htmlDataList.firstMatch(in: attrs, range: NSRange(location: 0, length: attrsNs.length)).flatMap { htmlGroup($0, 1, in: attrsNs) }
                let ordered = kind.map { $0 == "ordered" } ?? (lists.last?.ordered ?? false)
                let depth = max(1, lists.count)
                var marker = "\u{2022} "
                if ordered {
                    if !lists.isEmpty { lists[lists.count - 1].count += 1 }
                    marker = "\(lists.last?.count ?? 1). "
                }
                emit(String(repeating: "    ", count: depth - 1) + marker)
            }
        default:
            break
        }
        bold = max(0, bold)
        italic = max(0, italic)
        underline = max(0, underline)
        strike = max(0, strike)
        if closing && htmlBlocks.contains(name) { newline() }
    }

    while let last = runs.last {
        var trimmed = last.text
        while let c = trimmed.last, c.isWhitespace || c == "\u{00a0}" { trimmed.removeLast() }
        if trimmed.isEmpty {
            runs.removeLast()
            continue
        }
        runs[runs.count - 1].text = trimmed
        break
    }
    while let first = runs.first, first.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        runs.removeFirst()
    }
    return runs
}

func htmlToPlainText(_ html: String?) -> String {
    guard let html, !html.isEmpty else { return "" }
    return parseHtmlRuns(html).map(\.text).joined()
}

func plainTextToHtml(_ text: String) -> String {
    func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
    return text.components(separatedBy: "\n")
        .map { $0.trimmingCharacters(in: .whitespaces).isEmpty ? "<p><br></p>" : "<p>\(esc($0))</p>" }
        .joined()
}

func editedHtml(_ original: String?, _ edited: String) -> String {
    let source = original ?? ""
    if !looksLikeHtml(source) { return edited }
    if edited == htmlToPlainText(source) { return source }
    if edited.isEmpty { return edited }
    return plainTextToHtml(edited)
}

struct HtmlText: View {
    @Environment(\.defaultTextStyle) private var inherited
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    let html: String
    var style: TextStyle? = nil
    var linkColor: Color? = nil
    var maxLines: Int? = nil

    init(_ html: String, style: TextStyle? = nil, linkColor: Color? = nil, maxLines: Int? = nil) {
        self.html = html
        self.style = style
        self.linkColor = linkColor
        self.maxLines = maxLines
    }

    var body: some View {
        let s = inherited.merge(style)
        let size = (s.fontSize ?? 14) * AppFont.textScale(dynamicTypeSize)
        let family = s.fontFamily ?? .w400
        let link = linkColor ?? MaterialScheme.of(colorScheme).primary
        var attributed = AttributedString()
        for run in parseHtmlRuns(html) {
            var piece = AttributedString(run.text)
            if run.bold || run.italic || run.scale != 1 {
                let runSize = size * run.scale
                let name = AppFont.flutterFontName(family: family, requested: run.bold ? .w700 : (s.fontWeight ?? .w400), size: runSize)
                piece.font = run.italic ? AppFont.fakeItalic(name, size: runSize) : Font.custom(name, fixedSize: runSize)
            }
            if run.underline { piece.underlineStyle = .single }
            if run.strike { piece.strikethroughStyle = .single }
            if let href = run.href, !href.isEmpty {
                piece.foregroundColor = link
                piece.link = URL(string: href)
            }
            attributed += piece
        }
        return Text(attributed)
            .style(style)
            .tint(link)
            .lineLimit(maxLines)
            .truncationMode(.tail)
    }
}
