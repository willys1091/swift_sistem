import SwiftUI

// Token desain Aglift: satu sumber untuk skala huruf, jarak, sudut, gerak,
// dan ukuran sasaran sentuh. Ukuran huruf, gerak tekan, dan sasaran sentuh
// dipakai layar lewat token ini. Jarak dan sudut masih ditulis sebagai angka
// di layar; angkanya mengikuti aturan skala di bawah.
// Pasangan Flutter: `lib/core/theme/app_tokens.dart` (nilainya harus sama;
// keduanya dicocokkan dengan satu tabel oleh `tools/design_tokens_check.py`
// dan `test/design_tokens_test.dart`).

/// Skala huruf. Delapan ukuran, masing-masing punya peran; jangan menambah
/// ukuran di luar daftar ini (dijaga oleh `tools/design_tokens_check.py`).
enum AppFontSize {
    /// Angka di lencana hitung dan cip yang sangat rapat.
    static let micro: CGFloat = 10
    /// Keterangan kecil: label cip, cap waktu, teks bantu.
    static let caption: CGFloat = 11
    /// Teks sekunder / meta di bawah judul.
    static let small: CGFloat = 12
    /// Teks badan, isian formulir, label tombol.
    static let body: CGFloat = 14
    /// Judul kartu dan judul bagian.
    static let title: CGFloat = 16
    /// Judul layar (bilah atas) dan judul lembar.
    static let heading: CGFloat = 18
    /// Judul utama halaman dan angka ringkasan.
    static let display: CGFloat = 22
    /// Angka utama (nominal) dan judul layar masuk.
    static let hero: CGFloat = 26

    static let scale: [CGFloat] = [micro, caption, small, body, title, heading, display, hero]
}

/// Skala jarak (pt). Aturan: genap sampai 16, kelipatan 4 di atasnya (20, 24,
/// 28, 32, ...); 0, 1, dan 2 boleh. Enum ini memuat nilai yang bernama; layar
/// menulis angkanya langsung dan penjaga memeriksa angka itu terhadap aturan.
enum AppSpacing {
    static let s2: CGFloat = 2
    static let s4: CGFloat = 4
    static let s6: CGFloat = 6
    static let s8: CGFloat = 8
    static let s10: CGFloat = 10
    static let s12: CGFloat = 12
    static let s14: CGFloat = 14
    static let s16: CGFloat = 16
    static let s20: CGFloat = 20
    static let s24: CGFloat = 24
    static let s32: CGFloat = 32
    static let s40: CGFloat = 40
    static let s48: CGFloat = 48

    /// Tepi kiri-kanan isi layar.
    static let screen: CGFloat = s16
    /// Bantalan dalam kartu.
    static let card: CGFloat = s16
    /// Celah antarkartu dalam daftar.
    static let cardGap: CGFloat = s12
    /// Celah antarbagian dalam satu layar.
    static let section: CGFloat = s24
    /// Bantalan lembar bawah dan dialog.
    static let sheet: CGFloat = s20

    static let scale: [CGFloat] = [0, 1, s2, s4, s6, s8, s10, s12, s14, s16, s20, s24, s32, s40, s48]
}

/// Sudut lengkung.
enum AppRadius {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let pill: CGFloat = 999
}

/// Gerak: durasi (detik) dan kurva untuk umpan balik tekan dan perpindahan keadaan.
enum AppMotion {
    /// Umpan balik tekan (turun).
    static let press: Double = 0.09
    /// Perubahan kecil: warna, opasitas, lepas tekan.
    static let fast: Double = 0.15
    /// Perpindahan keadaan baku.
    static let base: Double = 0.2
    /// Muncul / hilangnya panel dan lembar.
    static let slow: Double = 0.3

    /// Skala saat ditekan (kartu, baris, cip).
    static let pressedScale: CGFloat = 0.97
    /// Opasitas saat ditekan untuk sasaran kecil (ikon, tautan teks).
    static let pressedOpacity: Double = 0.6
}

/// Sasaran sentuh minimum. Pedoman iOS 44 pt; dipakai 48 agar sama dengan
/// versi Flutter (Material 48 dp) dan tetap di atas batas iOS.
enum AppTouch {
    static let min: CGFloat = 48

    /// Lebar zona ketuk tombol × di ujung cip (`.tapZone`).
    static let trailingZone: CGFloat = 36
}
