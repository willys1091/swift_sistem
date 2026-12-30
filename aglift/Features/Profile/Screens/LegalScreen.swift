import SwiftUI

private let legalHtmlBlock = try! NSRegularExpression(pattern: "<(p|ul|ol|h3)\\b[^>]*>[\\s\\S]*?</\\1>", options: .caseInsensitive)

func htmlBlocks(_ html: String) -> [String] {
    let ns = html as NSString
    let blocks = legalHtmlBlock.matches(in: html, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    return blocks.isEmpty ? [html] : blocks
}

struct LegalScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    let document: LegalDocument

    var body: some View {
        let isDark = colorScheme == .dark
        let content = legalContent(document)
        let titleColor = isDark ? Colors.white : AppColors.textPrimary
        let accent = isDark ? AppColors.accent : AppColors.primary

        Scaffold(
            appBar: { CustomAppBar(title: content.title) },
            body: {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 0) {
                            Icon(Icons.update_rounded, size: 18, color: accent)
                            Spacer().frame(width: 10)
                            Text(L10n.legalLastUpdated)
                                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: accent))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 10))
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08)))
                        Spacer().frame(height: 16)
                        LegalHtmlBlocks(html: content.intro, isDark: isDark)
                        ForEach(Array(content.sections.enumerated()), id: \.offset) { _, section in
                            Spacer().frame(height: 24)
                            Text(section.title)
                                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: titleColor, height: 1.35))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer().frame(height: 10)
                            LegalHtmlBlocks(html: section.body, isDark: isDark)
                        }
                    }
                    .padding(EdgeInsets.fromLTRB(20, 16, 20, 24))
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        )
    }
}

private struct LegalHtmlBlocks: View {
    let html: String
    let isDark: Bool

    var body: some View {
        let blocks = htmlBlocks(html)
        let bodyStyle = TextStyle(
            fontSize: AppFontSize.body,
            color: isDark ? Color.white.withValues(alpha: 0.75) : Color(hex: 0xFF3D3D5C),
            height: 1.6
        )
        let headingStyle = TextStyle(
            fontSize: AppFontSize.body,
            fontWeight: .w700,
            color: isDark ? Color.white.withValues(alpha: 0.9) : AppColors.textPrimary,
            height: 1.4
        )
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                let heading = block.lowercased().hasPrefix("<h3")
                if i > 0 {
                    Spacer().frame(height: heading ? 16 : 10)
                }
                if heading {
                    Text(htmlToPlainText(block))
                        .style(headingStyle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HtmlText(block, style: bodyStyle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
