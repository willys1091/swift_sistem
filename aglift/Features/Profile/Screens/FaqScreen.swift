import SwiftUI

struct FaqScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var query = ""
    @State private var expanded: Set<Int> = []

    private func clearSearch() {
        searchText = ""
        query = ""
    }

    private func toggle(_ index: Int) {
        if expanded.remove(index) == nil { expanded.insert(index) }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let entries = faqEntries()
        let q = query.lowercased()
        let visible = entries.indices.filter { i in
            q.isEmpty
                || entries[i].question.lowercased().contains(q)
                || htmlToPlainText(entries[i].answer).lowercased().contains(q)
        }
        let borderColor = isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey200

        Scaffold(
            appBar: { CustomAppBar(title: L10n.faqTitle) },
            body: {
                VStack(spacing: 0) {
                    InputField(
                        text: $searchText,
                        decoration: InputDecoration(
                            hintText: L10n.faqSearchHint,
                            prefixIcon: AnyView(Icon(Icons.search_rounded, size: 20, color: AppGlass.of(colorScheme).ink2)),
                            suffixIcon: searchText.isEmpty ? nil : AnyView(
                                IconButtonView(
                                    icon: Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                    tooltip: L10n.searchClear,
                                    onPressed: clearSearch
                                )
                            ),
                            fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
                            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            enabledBorder: .outline(radius: 12, color: borderColor, width: 1),
                            isDense: true
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white : AppColors.textPrimary),
                        textInputAction: .search,
                        onChanged: { v in query = v.trimmingCharacters(in: .whitespacesAndNewlines) }
                    )
                    .padding(EdgeInsets.fromLTRB(20, 16, 20, 8))
                    if visible.isEmpty {
                        FaqEmptyResult(message: L10n.faqNoResults)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(visible, id: \.self) { index in
                                    FaqCard(
                                        entry: entries[index],
                                        expanded: expanded.contains(index),
                                        isDark: isDark,
                                        onTap: { toggle(index) }
                                    )
                                }
                            }
                            .padding(EdgeInsets.fromLTRB(20, 8, 20, 24))
                        }
                        .scrollIndicators(.hidden)
                        .scrollDismissesKeyboard(.immediately)
                    }
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        )
    }
}

private struct FaqCard: View {
    let entry: FaqEntry
    let expanded: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        let borderColor = expanded
            ? AppColors.primary.withValues(alpha: isDark ? 0.5 : 0.35)
            : (isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey200)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                Icon(Icons.help_outline_rounded, size: 17, color: isDark ? AppColors.accent : AppColors.primary)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 9).fill(AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.12)))
                Spacer().frame(width: 12)
                Text(entry.question)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w600,
                        color: isDark ? Color.white.withValues(alpha: 0.9) : AppColors.textPrimary,
                        height: 1.35
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                Spacer().frame(width: 8)
                Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: expanded ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2)
                    .animation(.easeOutCubic(0.25)) { content in
                        content.rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .padding(.top, 6)
            }
            .padding(EdgeInsets.fromLTRB(14, 12, 12, 12))
            .contentShape(Rectangle())
            .pressable(action: onTap)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap() }
            FaqAnimatedSize(animation: .easeInOutCubic(0.32)) {
                if expanded {
                    HtmlText(entry.answer, style: TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? Color.white.withValues(alpha: 0.7) : AppColors.textSecondary,
                        height: 1.55
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Sejajar dengan teks pertanyaan: tepi 14 + ikon 32 + celah 12.
                    .padding(EdgeInsets.fromLTRB(14 + 32 + 12, 0, 16, 14))
                }
            }
        }
        .padding(1)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(isDark ? AppColors.darkSurface : AppColors.surface)
                .boxShadow([
                    BoxShadow(color: Color.black.withValues(alpha: isDark ? 0.15 : 0.04), blurRadius: 10, offset: .offset(0, 3)),
                ])
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(borderColor, lineWidth: 1)
                .animation(.linear(duration: 0.2), value: expanded)
        )
    }
}

private struct FaqAnimatedSize<Content: View>: View {
    let animation: Animation
    @ViewBuilder let content: () -> Content
    @State private var height: CGFloat?

    var body: some View {
        content()
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                if height == nil {
                    height = newHeight
                } else if height != newHeight {
                    withAnimation(animation) { height = newHeight }
                }
            }
            .frame(height: height, alignment: .top)
            .frame(maxWidth: .infinity, alignment: .top)
            .clipped()
    }
}

private struct FaqEmptyResult: View {
    let message: String

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.search_off_rounded, size: 48, color: AppColors.textDisabled)
            Spacer().frame(height: 12)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.textSecondary))
                .multilineTextAlignment(.center)
        }
        .padding(40)
    }
}
