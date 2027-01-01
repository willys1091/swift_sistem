import SwiftUI

struct AuthTextField: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let hint: String
    @Binding var text: String
    var isPassword = false
    var keyboardType: TextInputType = .text
    var errorText: String? = nil
    var prefixIcon: IconData? = nil
    var focus: FocusState<Bool>.Binding? = nil
    var textInputAction: TextInputAction? = nil
    var textContentType: UITextContentType? = nil
    var focusTrigger: Int = 0
    var onChanged: ((String) -> Void)? = nil
    var onSubmitted: ((String) -> Void)? = nil
    var autocorrect = true

    // Tinggi kotak isian = bantalan 16 + baris teks + bantalan 16. Baris teks InputField =
    // ukuran huruf x tinggi baris bodyLarge (14 x 1,5 = 21), jadi kotaknya 53, bukan 52:
    // dengan 52 cincin fokus kurang 1 pt di tepi bawah kotak. Di Flutter tingginya diukur
    // (ikut skala huruf sistem); di sini baris teks InputField tidak ikut skala, jadi tetap.
    private static let padV: CGFloat = 16
    private static let fieldHeight: CGFloat = max(AppTouch.min, padV * 2 + AppFontSize.body * (TextStyle.bodyLarge.height ?? 1.5))
    private static let radius: CGFloat = 12
    private static let ringWidth: CGFloat = 3
    private static let fill = Color(hex: 0xFFF2F2F7)
    private static let border = Color(hex: 0xFFE3E3EC)
    // Ikon awalan dan ikon mata. Terang: 3,5:1 di atas isi kolom (8E8EA6 hanya 2,9:1).
    private static let muted = Color(hex: 0xFF7F7F99)
    private static let mutedDark = Color(hex: 0xFF8E8EA6)
    private static let labelColor = Color(hex: 0xFF52526E)

    @State private var obscure = true
    @State private var focused = false

    var body: some View {
        let isDark = colorScheme == .dark
        let glass = AppGlass.of(colorScheme)
        // Tema gelap: biru aksen #0B5FCC hanya 2,8:1 di atas isi kolom gelap, jadi
        // fokus memakai biru terang seperti kolom isian lain (tema aplikasi).
        let focusColor = isDark ? AppColors.primaryLight : AppColors.primary
        let muted = isDark ? Self.mutedDark : Self.muted
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .style(TextStyle.googleFont(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Color.white.withValues(alpha: 0.75) : Self.labelColor, letterSpacing: 0.13))
            Spacer().frame(height: 8)
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle.googleFont(fontSize: AppFontSize.body, color: glass.ink2),
                    prefixIcon: prefixIcon.map { AnyView(Icon($0, size: 20, color: focused ? focusColor : muted)) },
                    suffixIcon: isPassword ? AnyView(
                        IconButtonView(
                            icon: obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                            size: 20,
                            color: muted,
                            tooltip: obscure ? L10n.loginShowPassword : L10n.loginHidePassword
                        ) {
                            obscure.toggle()
                        }
                    ) : nil,
                    filled: true,
                    fillColor: isDark
                        ? (focused ? AppColors.darkSurface : Color.white.withValues(alpha: 0.06))
                        : (focused ? AppColors.white : Self.fill),
                    contentPadding: EdgeInsets(top: Self.padV, leading: 16, bottom: Self.padV, trailing: 16),
                    enabledBorder: .outline(radius: Self.radius, color: isDark ? Color.white.withValues(alpha: 0.10) : Self.border, width: 1),
                    focusedBorder: .outline(radius: Self.radius, color: focusColor, width: 1.5),
                    errorBorder: .outline(radius: Self.radius, color: AppColors.error, width: 1),
                    focusedErrorBorder: .outline(radius: Self.radius, color: AppColors.error, width: 1.5),
                    errorText: errorText,
                    errorStyle: TextStyle(color: isDark ? glass.accentInk(AppColors.error) : Color(hex: 0xFFC62828))
                ),
                style: TextStyle.googleFont(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Colors.white : AppColors.textPrimary),
                keyboardType: keyboardType,
                textInputAction: textInputAction,
                obscureText: isPassword && obscure,
                obscurable: isPassword,
                cursorColor: focusColor,
                focus: focus,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                textContentType: textContentType,
                focusTrigger: focusTrigger,
                onFocusChange: { focused = $0 },
                autocorrect: autocorrect
            )
            .background(alignment: .top) {
                RoundedRectangle(cornerRadius: Self.radius + Self.ringWidth)
                    .strokeBorder(focusColor.withValues(alpha: 0.16), lineWidth: Self.ringWidth)
                    .frame(height: Self.fieldHeight + Self.ringWidth * 2)
                    .padding(.horizontal, -Self.ringWidth)
                    .offset(y: -Self.ringWidth)
                    .opacity(focused ? 1 : 0)
                    .animation(.linear(duration: 0.15), value: focused)
                    .allowsHitTesting(false)
            }
        }
    }
}
