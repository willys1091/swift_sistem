import SwiftUI

struct AuthPrimaryButton: View {
    let label: String
    let isLoading: Bool
    let onPressed: () -> Void

    var body: some View {
        Button(action: onPressed) {
            Group {
                if isLoading {
                    CircularProgressIndicator(color: AppColors.white, strokeWidth: 2, size: 20)
                } else {
                    Text(label)
                        .style(TextStyle.elevatedButton.copyWith(fontSize: AppFontSize.title, color: AppColors.white))
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(AuthPrimaryButtonStyle())
        .disabled(isLoading)
    }
}

private struct AuthPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(RoundedRectangle(cornerRadius: 12).fill(pressed ? Color(hex: 0xFF0A52B0) : AppColors.primary).animation(nil, value: pressed))
            .shadowLayers(RoundedRectangle(cornerRadius: 12), pressed ? [
                BoxShadow(color: Color(.sRGB, red: 11 / 255, green: 95 / 255, blue: 204 / 255, opacity: 0.24), blurRadius: 6, offset: .offset(0, 2)),
                BoxShadow(color: Color(.sRGB, red: 0 / 255, green: 26 / 255, blue: 54 / 255, opacity: 0.14), blurRadius: 2, offset: .offset(0, 1)),
            ] : [
                BoxShadow(color: Color(.sRGB, red: 11 / 255, green: 95 / 255, blue: 204 / 255, opacity: 0.28), blurRadius: 16, offset: .offset(0, 6)),
                BoxShadow(color: Color(.sRGB, red: 0 / 255, green: 26 / 255, blue: 54 / 255, opacity: 0.14), blurRadius: 2, offset: .offset(0, 1)),
            ])
            .scaleEffect(pressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}

struct AuthErrorBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        let dark = glass.isDark
        HStack(alignment: .center, spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 18, color: dark ? glass.chipInk(AppColors.error) : AppColors.error)
            Spacer().frame(width: 10)
            Text(message)
                .style(TextStyle.googleFont(fontSize: AppFontSize.body, fontWeight: .w500, color: dark ? glass.chipInk(AppColors.error) : Color(hex: 0xFFC62828), height: 1.3))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .padding(1)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(dark ? AppColors.error.withValues(alpha: 0.14) : Color(hex: 0xFFFDEDED)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.error.withValues(alpha: dark ? 0.38 : 0.24), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
