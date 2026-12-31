import SwiftUI
import UIKit

/// Getar aplikasi: satu makna, satu jenis getar. Pasangan Flutter: `AppHaptic`.
enum AppHaptic {
    /// Pilihan berpindah (tab, cip, segmen).
    case selection
    /// Aksi ringan diterima (centang, hapus cip, tarik-segarkan).
    case light
    /// Aksi berbobot (tekan lama, mulai seret, konfirmasi).
    case medium
    /// Berhasil disimpan / dikirim.
    case success
    /// Perlu perhatian.
    case warning
    /// Gagal.
    case error
}

enum AppHaptics {
    static func play(_ haptic: AppHaptic?) {
        guard let haptic else { return }
        switch haptic {
        case .selection: UISelectionFeedbackGenerator().selectionChanged()
        case .light: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .medium: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .error: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}

/// Sasaran ketuk dengan umpan balik tekan. Pasangan Flutter: `Pressable`.
///
/// Gesturnya tetap ketukan biasa (`.onTapGesture`), jadi geser / seret / gulir di
/// sekitarnya tidak berubah. Saat ketukan diterima isi meredup sebentar
/// (`scale` = true: mengecil sedikit, dipakai untuk kartu) dan getar opsional
/// dimainkan. `enabled` = false: ketukan ditelan tanpa reaksi.
struct Pressable<Label: View>: View {
    var scale: Bool = false
    var haptic: AppHaptic? = nil
    var enabled: Bool = true
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    /// Lama keadaan "ditekan" terlihat (sama dengan Flutter).
    private static var minVisible: Double { 0.11 }

    @State private var shown = false
    @State private var token = 0

    var body: some View {
        label()
            // Animasi berlingkup: hanya redup / skala yang dianimasikan. Dengan
            // `.animation(_:value:)` biasa, perubahan isi label yang terjadi di
            // ketukan yang sama (akordeon membuka, cip berganti warna) ikut
            // memakai durasi tekan 90 ms dan menimpa animasi aslinya.
            // Kurva = `AppMotion.standard` Flutter (easeOutCubic).
            .animation(.easeOutCubic(shown ? AppMotion.press : AppMotion.fast)) { content in
                content
                    .opacity(!scale && shown ? AppMotion.pressedOpacity : 1)
                    .scaleEffect(scale && shown ? AppMotion.pressedScale : 1)
            }
            .onTapGesture {
                guard enabled else { return }
                AppHaptics.play(haptic)
                token += 1
                let current = token
                shown = true
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.minVisible) {
                    if current == token { shown = false }
                }
                action()
            }
    }
}

extension View {
    /// Pengganti `.onTapGesture` untuk sasaran ketuk: ketukan yang sama, ditambah
    /// umpan balik tekan dan getar opsional. Penutup layar (backdrop), penyerap
    /// ketukan, dan pemberi fokus kolom tetap memakai `.onTapGesture`.
    func pressable(scale: Bool = false, haptic: AppHaptic? = nil, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Pressable(scale: scale, haptic: haptic, enabled: enabled, action: action) { self }
    }

    /// Zona ketuk yang lebih besar untuk ikon kecil (tombol × di cip dan kotak
    /// isian): persegi `side` berpusat di ikon, tanpa mengubah tata letak.
    /// Pasangan Flutter: `TrailingTapZone`.
    func tapZone(_ side: CGFloat = AppTouch.trailingZone, action: @escaping () -> Void) -> some View {
        overlay {
            Color.clear
                .frame(width: side, height: side)
                .contentShape(Rectangle())
                .onTapGesture {
                    AppHaptics.play(.light)
                    action()
                }
        }
    }
}
