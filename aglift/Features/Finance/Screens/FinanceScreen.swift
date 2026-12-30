import SwiftUI

struct FinanceScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var page: Int? = 0
    @State private var progress: CGFloat = 0

    var body: some View {
        let isDark = colorScheme == .dark
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: { buildAppBar(isDark: isDark) },
            body: {
                FinanceTabPager(count: 3, page: $page, progress: $progress) { index in
                    switch index {
                    case 0:
                        FinanceSummaryTab(isDark: isDark)
                    case 1:
                        FinancePlaceholderTab(
                            icon: Icons.receipt_long_rounded,
                            label: L10n.financeNoBills,
                            desc: L10n.financeNoBillsSubtitle,
                            isDark: isDark
                        )
                    default:
                        FinancePlaceholderTab(
                            icon: Icons.pie_chart_rounded,
                            label: L10n.financeNoReports,
                            desc: L10n.financeNoReportsSubtitle,
                            isDark: isDark
                        )
                    }
                }
            }
        )
    }

    private func buildAppBar(isDark: Bool) -> some View {
        MaterialAppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: AnyView(GlassBarBackground()),
            title: {
                Text(L10n.finance)
                    .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
            },
            leading: {
                IconButtonView(icon: Icons.arrow_back_ios_new_rounded, size: 20, color: isDark ? Colors.white : AppColors.textPrimary) {
                    AppRouter.shared.pop()
                }
            },
            actions: {
                IconButtonView(icon: Icons.date_range_rounded, color: isDark ? Colors.white70 : AppColors.textSecondary) {}
            },
            bottom: {
                // Tab bar segmented; 40 + 8 = tinggi baris tab sebelumnya (48).
                SegmentedTabBar(
                    labels: [L10n.financeSummary, L10n.financeBills, L10n.financeReports],
                    tabValue: progress
                ) { index in
                    withAnimation(.flutterEase(0.3)) { page = index }
                }
            }
        )
    }
}

private struct FinanceTabPager<Content: View>: View {
    let count: Int
    @Binding var page: Int?
    @Binding var progress: CGFloat
    @ViewBuilder let content: (Int) -> Content

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { index in
                    content(index)
                        .containerRelativeFrame([.horizontal, .vertical])
                        .id(index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.containerSize.width > 0 ? geometry.contentOffset.x / geometry.containerSize.width : 0
        } action: { _, newValue in
            progress = newValue
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

private struct FinanceSummaryTab: View {
    let isDark: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                balanceCard
                Spacer().frame(height: 24)
                Text(L10n.financeProjectSummary)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                Spacer().frame(height: 12)
                FinancePlaceholderTab(
                    icon: Icons.bar_chart_rounded,
                    label: L10n.financeNoData,
                    desc: L10n.financeNoDataSubtitle,
                    isDark: isDark
                )
            }
            .padding(EdgeInsets.fromLTRB(16, 20, 16, 40))
        }
    }

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Icon(Icons.account_balance_wallet_rounded, size: 16, color: Colors.white)
                Spacer().frame(width: 6)
                Text(L10n.financeTotalBudget)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w500, color: Colors.white))
            }
            Spacer().frame(height: 10)
            Text("Rp 0")
                .style(TextStyle(fontSize: AppFontSize.hero, fontWeight: .w800, color: Colors.white))
            Spacer().frame(height: 16)
            HStack(spacing: 0) {
                FinanceMiniStat(label: L10n.financeUsed, value: "Rp 0", color: Colors.white)
                Spacer().frame(width: 24)
                FinanceMiniStat(label: L10n.financeRemaining, value: "Rp 0", color: Colors.white)
            }
        }
        .padding(.all(20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(LinearGradient(colors: [Color(hex: 0xFF00796B), Color(hex: 0xFF00695C)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .boxShadow(color: Color(hex: 0xFF00695C).withValues(alpha: 0.35), blurRadius: 20, offset: .offset(0, 8))
        )
    }
}

private struct FinanceMiniStat: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w500, color: color))
            Spacer().frame(height: 2)
            Text(value)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: color))
        }
    }
}

private struct FinancePlaceholderTab: View {
    let icon: IconData
    let label: String
    let desc: String
    let isDark: Bool

    var body: some View {
        VStack(spacing: 0) {
            Icon(icon, size: 32, color: Colors.white)
                .frame(width: 72, height: 72)
                .background(
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: 0xFF00796B), Color(hex: 0xFF00695C)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .boxShadow(color: Color(hex: 0xFF00695C).withValues(alpha: 0.3), blurRadius: 16, offset: .offset(0, 6))
                )
            Spacer().frame(height: 16)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
            Spacer().frame(height: 6)
            Text(desc)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2, height: 1.5))
                .multilineTextAlignment(.center)
        }
        .padding(.all(40))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
