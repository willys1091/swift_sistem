import SwiftUI

extension Color {
    init(hex: UInt32) {
        let a = Double((hex >> 24) & 0xFF) / 255
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    func withValues(alpha: Double) -> Color {
        opacity(alpha)
    }
}

enum AppColors {
    // Aksen biru (20 Nov 2026): sama dengan web sistem (#1D82F5 / #0B5FCC) dan navy dashboard.
    // Sebelumnya ungu: 6A5ACD / 7B68EE / 483D8B / 2E1A5C / 9B8EFF.
    static let primary = Color(hex: 0xFF0B5FCC)
    static let primaryLight = Color(hex: 0xFF1D82F5)
    static let primaryDark = Color(hex: 0xFF0A3463)
    static let primaryDeep = Color(hex: 0xFF001A36)
    static let accent = Color(hex: 0xFF7FB3FF)

    static let success = Color(hex: 0xFF4CAF50)
    static let warning = Color(hex: 0xFFFFC107)
    static let error = Color(hex: 0xFFE53935)
    static let info = Color(hex: 0xFF2196F3)

    // Varian kuat: latar pesan berteks putih (snackbar, toast, spanduk).
    // Kontras teks putih >= 4,5:1, dijaga tools/design_tokens_check.py:
    // success 5,1 / warning 4,6 / error 5,0 (varian biasa: 2,8 / 1,6 / 4,2).
    // Teks bar berlatar warna diputihkan SnackBarLayer; toast menyetel textColor: .white.
    static let successStrong = Color(hex: 0xFF2E7D32)
    static let warningStrong = Color(hex: 0xFFB85C00)
    static let errorStrong = Color(hex: 0xFFD32F2F)

    static let white = Color(hex: 0xFFFFFFFF)
    static let black = Color(hex: 0xFF000000)
    static let grey100 = Color(hex: 0xFFF5F5F5)
    static let grey200 = Color(hex: 0xFFEEEEEE)
    static let grey300 = Color(hex: 0xFFE0E0E0)
    static let grey400 = Color(hex: 0xFFBDBDBD)
    static let grey500 = Color(hex: 0xFF9E9E9E)
    static let grey600 = Color(hex: 0xFF757575)
    static let grey700 = Color(hex: 0xFF616161)
    static let grey800 = Color(hex: 0xFF424242)
    static let grey900 = Color(hex: 0xFF212121)

    static let background = Color(hex: 0xFFF8F8FC)
    static let surface = Color(hex: 0xFFFFFFFF)
    static let surfaceVariant = Color(hex: 0xFFF0EEF8)

    static let darkBg = Color(hex: 0xFF12122A)
    static let darkSurface = Color(hex: 0xFF1C1C32)

    static let textPrimary = Color(hex: 0xFF1A1A2E)
    static let textSecondary = Color(hex: 0xFF64647F)
    static let textDisabled = Color(hex: 0xFFB0B0C8)
    static let textOnPrimary = Color(hex: 0xFFFFFFFF)

    static let teal = Color(hex: 0xFF009688)
    static let purple = Color(hex: 0xFF9C27B0)
}

enum Colors {
    static let white = Color(hex: 0xFFFFFFFF)
    static let black = Color(hex: 0xFF000000)
    static let transparent = Color.clear
    static let white70 = Color(hex: 0xB3FFFFFF)
    static let white60 = Color(hex: 0x99FFFFFF)
    static let white54 = Color(hex: 0x8AFFFFFF)
    static let white38 = Color(hex: 0x62FFFFFF)
    static let white24 = Color(hex: 0x3DFFFFFF)
    static let white12 = Color(hex: 0x1FFFFFFF)
    static let white10 = Color(hex: 0x1AFFFFFF)
    static let black87 = Color(hex: 0xDD000000)
    static let black54 = Color(hex: 0x8A000000)
    static let black45 = Color(hex: 0x73000000)
    static let black38 = Color(hex: 0x61000000)
    static let black26 = Color(hex: 0x42000000)
    static let black12 = Color(hex: 0x1F000000)

    static let red = Color(hex: 0xFFF44336)
    static let red50 = Color(hex: 0xFFFFEBEE)
    static let red100 = Color(hex: 0xFFFFCDD2)
    static let red300 = Color(hex: 0xFFE57373)
    static let red400 = Color(hex: 0xFFEF5350)
    static let red700 = Color(hex: 0xFFD32F2F)
    static let pink = Color(hex: 0xFFE91E63)
    static let purple = Color(hex: 0xFF9C27B0)
    static let deepPurple = Color(hex: 0xFF673AB7)
    static let indigo = Color(hex: 0xFF3F51B5)
    static let blue = Color(hex: 0xFF2196F3)
    static let blue700 = Color(hex: 0xFF1976D2)
    static let lightBlue = Color(hex: 0xFF03A9F4)
    static let cyan = Color(hex: 0xFF00BCD4)
    static let teal = Color(hex: 0xFF009688)
    static let green = Color(hex: 0xFF4CAF50)
    static let green700 = Color(hex: 0xFF388E3C)
    static let lightGreen = Color(hex: 0xFF8BC34A)
    static let lime = Color(hex: 0xFFCDDC39)
    static let yellow = Color(hex: 0xFFFFEB3B)
    static let amber = Color(hex: 0xFFFFC107)
    static let amber700 = Color(hex: 0xFFFFA000)
    static let orange = Color(hex: 0xFFFF9800)
    static let orange700 = Color(hex: 0xFFF57C00)
    static let deepOrange = Color(hex: 0xFFFF5722)
    static let brown = Color(hex: 0xFF795548)
    static let grey = Color(hex: 0xFF9E9E9E)
    static let blueGrey = Color(hex: 0xFF607D8B)
}

struct MaterialScheme {
    let primary: Color
    let onPrimary: Color
    let primaryContainer: Color
    let onPrimaryContainer: Color
    let secondary: Color
    let secondaryContainer: Color
    let onSecondaryContainer: Color
    let error: Color
    let surface: Color
    let onSurface: Color
    let onSurfaceVariant: Color
    let surfaceContainerLowest: Color
    let surfaceContainerLow: Color
    let surfaceContainer: Color
    let surfaceContainerHigh: Color
    let surfaceContainerHighest: Color
    let outline: Color
    let outlineVariant: Color
    let inverseSurface: Color
    let onInverseSurface: Color
    let scaffoldBackground: Color
    let defaultText: Color
    let hint: Color
    let disabled: Color
    let divider: Color
    let appBarBackground: Color
    let cardColor: Color
    let cardBorder: Color
    let inputFill: Color
    let inputBorder: Color
    let inputFocusedBorder: Color
    let inputHint: Color
    let textButtonForeground: Color?

    static let light = MaterialScheme(
        primary: Color(hex: 0xFF0B5FCC),
        onPrimary: Color(hex: 0xFFFFFFFF),
        primaryContainer: Color(hex: 0xFFD8E2FF),
        onPrimaryContainer: Color(hex: 0xFF2C4678),
        secondary: Color(hex: 0xFF7FB3FF),
        secondaryContainer: Color(hex: 0xFFDBE2F9),
        onSecondaryContainer: Color(hex: 0xFF3F4759),
        error: Color(hex: 0xFFE53935),
        surface: Color(hex: 0xFFFFFFFF),
        onSurface: Color(hex: 0xFF1A1B20),
        onSurfaceVariant: Color(hex: 0xFF44474F),
        surfaceContainerLowest: Color(hex: 0xFFFFFFFF),
        surfaceContainerLow: Color(hex: 0xFFF3F3FA),
        surfaceContainer: Color(hex: 0xFFEEEDF4),
        surfaceContainerHigh: Color(hex: 0xFFE8E7EF),
        surfaceContainerHighest: Color(hex: 0xFFE2E2E9),
        outline: Color(hex: 0xFF757780),
        outlineVariant: Color(hex: 0xFFC5C6D0),
        inverseSurface: Color(hex: 0xFF2F3036),
        onInverseSurface: Color(hex: 0xFFF0F0F7),
        scaffoldBackground: Color.clear,
        defaultText: Color(hex: 0xFF1D1B20),
        hint: Color(hex: 0x99000000),
        disabled: Color(hex: 0x61000000),
        divider: AppGlass.light.sep,
        appBarBackground: AppGlass.light.bar,
        cardColor: AppGlass.light.fill,
        cardBorder: AppGlass.light.sep,
        inputFill: Color(hex: 0xFFF5F5F5),
        inputBorder: Color(hex: 0xFFE0E0E0),
        inputFocusedBorder: Color(hex: 0xFF0B5FCC),
        inputHint: Color(hex: 0xFF5B6678), // abu terbaca (= ink2 terang); dulu #B0B0C8 hanya 2:1
        textButtonForeground: nil
    )

    static let dark = MaterialScheme(
        primary: Color(hex: 0xFF1D82F5),
        onPrimary: Color(hex: 0xFF122F60),
        primaryContainer: Color(hex: 0xFF2C4678),
        onPrimaryContainer: Color(hex: 0xFFD8E2FF),
        secondary: Color(hex: 0xFF7FB3FF),
        secondaryContainer: Color(hex: 0xFF3F4759),
        onSecondaryContainer: Color(hex: 0xFFDBE2F9),
        error: Color(hex: 0xFFE53935),
        surface: Color(hex: 0xFF121318),
        onSurface: Color(hex: 0xFFE2E2E9),
        onSurfaceVariant: Color(hex: 0xFFC5C6D0),
        surfaceContainerLowest: Color(hex: 0xFF0C0E13),
        surfaceContainerLow: Color(hex: 0xFF1A1B20),
        surfaceContainer: Color(hex: 0xFF1E1F25),
        surfaceContainerHigh: Color(hex: 0xFF282A2F),
        surfaceContainerHighest: Color(hex: 0xFF33353A),
        outline: Color(hex: 0xFF8E9099),
        outlineVariant: Color(hex: 0xFF44474F),
        inverseSurface: Color(hex: 0xFFE2E2E9),
        onInverseSurface: Color(hex: 0xFF2F3036),
        scaffoldBackground: Color.clear,
        defaultText: Color(hex: 0xFFE6E0E9),
        hint: Color(hex: 0x99FFFFFF),
        disabled: Color(hex: 0x62FFFFFF),
        divider: AppGlass.dark.sep,
        appBarBackground: AppGlass.dark.bar,
        cardColor: AppGlass.dark.fill,
        cardBorder: AppGlass.dark.sep,
        inputFill: Color(hex: 0xFF22223A),
        inputBorder: Color(hex: 0xFF30305A),
        inputFocusedBorder: Color(hex: 0xFF1D82F5),
        inputHint: Color(hex: 0xFF6B6B8A),
        textButtonForeground: AppGlass.dark.accentInk(AppColors.primary)
    )

    static func of(_ scheme: ColorScheme) -> MaterialScheme {
        scheme == .dark ? .dark : .light
    }
}
