import SwiftUI
import UIKit

struct ComingSoonScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let icon: IconData
    let color: Color
    let message: String

    private var deep: Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return Color(.sRGB, red: Double(r) * 0.65, green: Double(g) * 0.65, blue: Double(b) * 0.65, opacity: Double(a))
    }

    var body: some View {
        let isDark = colorScheme == .dark
        Scaffold(
            appBar: { CustomAppBar(title: title) },
            body: {
                VStack(spacing: 0) {
                    Icon(icon, size: 32, color: Colors.white)
                        .frame(width: 72, height: 72)
                        .background(
                            Circle()
                                .fill(LinearGradient(colors: [color, deep], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .boxShadow(color: deep.withValues(alpha: 0.3), blurRadius: 16, offset: .offset(0, 6))
                        )
                    Spacer().frame(height: 16)
                    Text(L10n.financeModuleComingSoon)
                        .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                    Spacer().frame(height: 6)
                    Text(message)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppColors.textSecondary, height: 1.5))
                        .multilineTextAlignment(.center)
                }
                .padding(.all(40))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        )
    }
}
