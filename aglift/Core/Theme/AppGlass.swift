import SwiftUI
import UIKit

struct AppGlass {
    let isDark: Bool
    let page: Color
    let wallpaperAsset: String
    let fill: Color
    let inset: Color
    let sep: Color
    let ink: Color
    let ink2: Color
    let track: Color
    let bar: Color
    let sheet: Color
    let menu: Color
    let dialog: Color
    let rimAngle: Double
    let rimColors: [Color]
    let rimStops: [CGFloat]
    let sheenAngle: Double
    let sheenColors: [Color]
    let sheenStops: [CGFloat]
    let bevel: Color
    let bevelWidth: CGFloat
    let glowTop: Color
    let shadeBottom: Color
    let shadows: [BoxShadow]
    let barShadows: [BoxShadow]

    static let light = AppGlass(
        isDark: false,
        page: Color(hex: 0xFFE9EEF6),
        wallpaperAsset: "plain_light",
        fill: Color(hex: 0xB3FFFFFF),
        inset: Color(hex: 0x80FFFFFF),
        sep: Color(hex: 0x1F3C3C43),
        ink: Color(hex: 0xFF28313C),
        ink2: Color(hex: 0xFF5B6678),
        track: Color(hex: 0x1F767680),
        bar: Color(hex: 0xB8FFFFFF),
        sheet: Color(hex: 0xEBF6F7FB),
        menu: Color(hex: 0xF7F8F8FB),
        dialog: Color(hex: 0xFAFAFAFC),
        rimAngle: 145,
        rimColors: [
            Color(hex: 0xFFFFFFFF),
            Color(hex: 0x8CFFFFFF),
            Color(hex: 0x52788AAA),
            Color(hex: 0x80FFFFFF),
            Color(hex: 0xFFFFFFFF),
        ],
        rimStops: [0, 0.18, 0.5, 0.82, 1],
        sheenAngle: 165,
        sheenColors: [Color(hex: 0x8CFFFFFF), Color(hex: 0x29FFFFFF), Color(hex: 0x00FFFFFF)],
        sheenStops: [0, 90, 200],
        bevel: Color(hex: 0xFFFFFFFF),
        bevelWidth: 1.5,
        glowTop: Color(hex: 0x73FFFFFF),
        shadeBottom: Color(hex: 0x121E326E),
        shadows: [
            BoxShadow(color: Color(hex: 0x140F172A), spreadRadius: 0.5),
            BoxShadow(color: Color(hex: 0x140F172A), blurRadius: 6, spreadRadius: -3, offset: .offset(0, 3)),
            BoxShadow(color: Color(hex: 0x5C1E326E), blurRadius: 40, spreadRadius: -20, offset: .offset(0, 22)),
        ],
        barShadows: [
            BoxShadow(color: Color(hex: 0x0D0F172A), blurRadius: 2, offset: .offset(0, 1)),
            BoxShadow(color: Color(hex: 0x330F172A), blurRadius: 25, spreadRadius: -12, offset: .offset(0, 10)),
        ]
    )

    static let dark = AppGlass(
        isDark: true,
        page: Color(hex: 0xFF0C1122),
        wallpaperAsset: "plain_dark",
        fill: Color(hex: 0x94161A2E),
        inset: Color(hex: 0x0CFFFFFF),
        sep: Color(hex: 0x17FFFFFF),
        ink: Color(hex: 0xFFF1F3F8),
        ink2: Color(hex: 0xFFA3ADBD),
        track: Color(hex: 0x3D767680),
        bar: Color(hex: 0xA81A1C2A),
        sheet: Color(hex: 0xEB1C1F2E),
        menu: Color(hex: 0xF5222432),
        dialog: Color(hex: 0xF71C1E2C),
        rimAngle: 150,
        rimColors: [
            Color(hex: 0x4DFFFFFF),
            Color(hex: 0x14FFFFFF),
            Color(hex: 0x05FFFFFF),
            Color(hex: 0x0FFFFFFF),
            Color(hex: 0x33FFFFFF),
        ],
        rimStops: [0, 0.24, 0.5, 0.8, 1],
        sheenAngle: 170,
        sheenColors: [Color(hex: 0x1FFFFFFF), Color(hex: 0x08FFFFFF), Color(hex: 0x00FFFFFF)],
        sheenStops: [0, 70, 160],
        bevel: Color(hex: 0x29FFFFFF),
        bevelWidth: 1,
        glowTop: Color(hex: 0x0AFFFFFF),
        shadeBottom: Color(hex: 0x00000000),
        shadows: [
            BoxShadow(color: Color(hex: 0x80000000), spreadRadius: 0.5),
            BoxShadow(color: Color(hex: 0x99000000), blurRadius: 27, spreadRadius: -14, offset: .offset(0, 12)),
        ],
        barShadows: [
            BoxShadow(color: Color(hex: 0x4D000000), blurRadius: 2, offset: .offset(0, 1)),
            BoxShadow(color: Color(hex: 0x8C000000), blurRadius: 25, spreadRadius: -10, offset: .offset(0, 10)),
        ]
    )

    static func of(_ scheme: ColorScheme) -> AppGlass {
        scheme == .dark ? .dark : .light
    }

    static func onDarkGlass(_ color: Color, minLuminance: Double = 0.30) -> Color {
        var t = 0.0
        while t <= 1.0 {
            let c = Color.lerp(color, Color(hex: 0xFFFFFFFF), t)
            if c.computeLuminance() >= minLuminance { return c }
            t += 0.05
        }
        return Color(hex: 0xFFFFFFFF)
    }

    func accentInk(_ color: Color) -> Color {
        isDark ? AppGlass.onDarkGlass(color) : color
    }

    /// Tema terang: warna yang terlalu muda (kuning, hijau, oranye, biru langit)
    /// digelapkan sampai teks kecil >= 4.5:1 di atas tint-nya; aksen merek tidak berubah.
    func chipInk(_ color: Color) -> Color {
        isDark ? AppGlass.onDarkGlass(color, minLuminance: 0.40) : AppGlass.onLightGlass(color, maxLuminance: 0.15)
    }

    /// Teks kecil berwarna (label prioritas/status, judul bulan, tautan) di atas kaca:
    /// tema gelap = accentInk; tema terang digelapkan seperlunya sampai >= 4.5:1.
    func textInk(_ color: Color) -> Color {
        isDark ? AppGlass.onDarkGlass(color) : AppGlass.onLightGlass(color, maxLuminance: 0.16)
    }

    static func onLightGlass(_ color: Color, maxLuminance: Double = 0.11) -> Color {
        var t = 0.0
        while t <= 1.0 {
            let c = Color.lerp(color, Color(hex: 0xFF000000), t)
            if c.computeLuminance() <= maxLuminance { return c }
            t += 0.05
        }
        return Color(hex: 0xFF000000)
    }

    func sheetAccentInk(_ color: Color) -> Color {
        isDark ? AppGlass.onDarkGlass(color) : AppGlass.onLightGlass(color)
    }

    func sheetChipInk(_ color: Color) -> Color {
        isDark ? AppGlass.onDarkGlass(color, minLuminance: 0.40) : AppGlass.onLightGlass(color)
    }

    /// Teks/ikon kecil berwarna yang berdiri langsung di atas wallpaper (pil "Lihat Semua" di kepala
    /// bagian Beranda), bukan di atas kartu: di tema terang tinta digelapkan sedikit lagi
    /// (biru aksen 3,6 -> 4,6:1). Tema gelap sama dengan accentInk.
    func wallpaperInk(_ color: Color) -> Color {
        isDark ? AppGlass.onDarkGlass(color) : AppGlass.onLightGlass(color, maxLuminance: 0.10)
    }

    /// Isi tombol berlabel putih. Tema terang: warna yang terlalu muda (hijau
    /// "Setujui" #4CAF50 = 2.8:1) digelapkan sampai putih >= 4.5:1. Tema gelap:
    /// apa adanya, labelnya diatur labelOn.
    func solidFill(_ color: Color) -> Color {
        isDark ? color : AppGlass.onLightGlass(color, maxLuminance: 0.18)
    }

    static func labelOn(_ colorScheme: ColorScheme, _ background: Color) -> Color? {
        guard colorScheme == .dark else { return nil }
        let white = Color(hex: 0xFFFFFFFF)
        return contrast(white, background) > contrast(MaterialScheme.of(colorScheme).onPrimary, background) ? white : nil
    }

    private static func contrast(_ a: Color, _ b: Color) -> Double {
        let la = a.computeLuminance()
        let lb = b.computeLuminance()
        return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05)
    }
}

extension Color {
    var argbComponents: (a: Double, r: Double, g: Double, b: Double) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(a), Double(r), Double(g), Double(b))
    }

    var alphaValue: Double { argbComponents.a }

    static func lerp(_ a: Color, _ b: Color, _ t: Double) -> Color {
        let x = a.argbComponents
        let y = b.argbComponents
        func mix(_ p: Double, _ q: Double) -> Double { min(1, max(0, p + (q - p) * t)) }
        return Color(.sRGB, red: mix(x.r, y.r), green: mix(x.g, y.g), blue: mix(x.b, y.b), opacity: mix(x.a, y.a))
    }

    func computeLuminance() -> Double {
        let c = argbComponents
        func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    static func alphaBlend(_ foreground: Color, _ background: Color) -> Color {
        let f = foreground.argbComponents
        let b = background.argbComponents
        if f.a == 0 { return background }
        let invAlpha = 1 - f.a
        var backAlpha = b.a
        if backAlpha == 1 {
            return Color(.sRGB, red: f.a * f.r + invAlpha * b.r, green: f.a * f.g + invAlpha * b.g, blue: f.a * f.b + invAlpha * b.b, opacity: 1)
        }
        backAlpha = backAlpha * invAlpha
        let outAlpha = f.a + backAlpha
        return Color(
            .sRGB,
            red: (f.r * f.a + b.r * backAlpha) / outAlpha,
            green: (f.g * f.a + b.g * backAlpha) / outAlpha,
            blue: (f.b * f.a + b.b * backAlpha) / outAlpha,
            opacity: outAlpha
        )
    }
}

extension View {
    func insetDecoration(_ glass: AppGlass, radius: CGFloat = 12) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(glass.inset))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(glass.sep, lineWidth: 1))
    }
}
