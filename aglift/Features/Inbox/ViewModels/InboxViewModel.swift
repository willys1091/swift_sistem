import Foundation
import Observation

@Observable
final class InboxViewModel {
    private let api: ApiService
    private let storage: StorageService

    private(set) var emails: [EmailModel] = []
    private(set) var isLoading = false
    private(set) var error: String?

    var unreadEmails: [EmailModel] { emails.filter { !$0.isRead } }

    init(api: ApiService, storage: StorageService) {
        self.api = api
        self.storage = storage
    }

    private static let dummyEmails: [EmailModel] = [
        EmailModel(
            id: "1",
            fromName: "Budi Santoso",
            fromEmail: "budi.santoso@perusahaan.com",
            subject: "Laporan Bulanan Maret 2026",
            preview:
                "Halo, terlampir laporan bulanan untuk bulan Maret 2026. Mohon ditinjau sebelum rapat hari Jumat.",
            body: """
            Halo,

            Terlampir laporan bulanan untuk bulan Maret 2026. Mohon ditinjau sebelum rapat hari Jumat.

            Beberapa poin penting yang perlu diperhatikan:
            1. Pencapaian target penjualan: 94% dari target
            2. Pengeluaran operasional meningkat 3% dari bulan sebelumnya
            3. Tim baru bergabung pada minggu ketiga

            Mohon konfirmasi kehadiran untuk rapat Jumat pukul 09.00 WIB.

            Terima kasih,
            Budi Santoso
            Manager Operasional
            """,
            receivedAt: DateTime.now().subtract(Duration(hours: 1, minutes: 23)),
            attachments: ["laporan_maret_2026.pdf"]
        ),
        EmailModel(
            id: "2",
            fromName: "Sari Dewi",
            fromEmail: "sari.dewi@vendor.co.id",
            subject: "Penawaran Harga Peralatan IT Q2 2026",
            preview:
                "Dengan hormat, kami mengajukan penawaran harga terbaru untuk kebutuhan peralatan IT kuartal kedua.",
            body: """
            Dengan hormat,

            Kami dari PT. Teknologi Maju mengajukan penawaran harga terbaru untuk kebutuhan peralatan IT kuartal kedua tahun 2026.

            Daftar item:
            - Laptop Bisnis (Core i7, 16GB RAM): Rp 15.500.000/unit
            - Monitor 27" 4K: Rp 4.200.000/unit
            - Docking Station: Rp 1.800.000/unit

            Harga sudah termasuk garansi 2 tahun dan layanan after-sales.

            Kami siap melakukan presentasi produk apabila diperlukan.

            Hormat kami,
            Sari Dewi
            Sales Manager — PT. Teknologi Maju
            """,
            receivedAt: DateTime.now().subtract(Duration(hours: 3, minutes: 47)),
            attachments: ["penawaran_IT_Q2_2026.pdf", "katalog_produk.pdf"]
        ),
        EmailModel(
            id: "3",
            fromName: "Sistem Notifikasi",
            fromEmail: "noreply@internal.sistem",
            subject: "[ALERT] Server Backup Selesai — 02 April 2026",
            preview:
                "Proses backup otomatis telah selesai pada 02/04/2026 02:30 WIB. Total data: 487 GB. Status: SUKSES.",
            body: """
            [NOTIFIKASI OTOMATIS — Harap tidak membalas email ini]

            Proses backup otomatis telah selesai dengan detail berikut:

            Tanggal  : 02 April 2026
            Waktu    : 02:30:14 WIB
            Durasi   : 1 jam 12 menit
            Data     : 487.3 GB
            Lokasi   : NAS-BACKUP-01 / Volume1
            Status   : ✓ SUKSES

            Tidak ada error yang ditemukan selama proses backup.

            — Sistem Monitoring Otomatis
            """,
            receivedAt: DateTime.now().subtract(Duration(hours: 6)),
            attachments: []
        ),
        EmailModel(
            id: "4",
            fromName: "Ahmad Fauzi",
            fromEmail: "a.fauzi@divisi-hrd.com",
            subject: "Undangan: Town Hall Meeting Q2 — 10 April 2026",
            preview:
                "Kami mengundang seluruh karyawan untuk menghadiri Town Hall Meeting Q2 pada Jumat, 10 April 2026.",
            body: """
            Kepada seluruh karyawan,

            Dengan hormat kami mengundang Anda untuk menghadiri:

            📅 Town Hall Meeting Q2 2026
            🗓 Jumat, 10 April 2026
            🕘 09.00 — 11.00 WIB
            📍 Ruang Serbaguna Lt. 3

            Agenda:
            1. Sambutan Direktur Utama
            2. Review capaian Q1 2026
            3. Target dan strategi Q2 2026
            4. Sesi tanya jawab

            Kehadiran seluruh karyawan sangat diharapkan. Konfirmasi kehadiran paling lambat Rabu, 8 April 2026.

            Terima kasih,
            Ahmad Fauzi
            Divisi HRD
            """,
            receivedAt: DateTime.now().subtract(Duration(days: 1, hours: 2)),
            attachments: []
        ),
        EmailModel(
            id: "5",
            fromName: "Rina Kusuma",
            fromEmail: "rina.k@accounting.internal",
            subject: "Reminder: Submission Klaim Reimburse Maret — Deadline Besok",
            preview:
                "Ini adalah pengingat bahwa batas akhir pengajuan klaim reimburse untuk bulan Maret adalah besok pukul 17.00 WIB.",
            body: """
            Halo Tim,

            Ini adalah pengingat bahwa batas akhir pengajuan klaim reimburse untuk bulan Maret 2026 adalah:

            ⏰ Besok, 4 April 2026 pukul 17.00 WIB

            Dokumen yang diperlukan:
            ✓ Formulir klaim (form-reimburse-v3.xlsx)
            ✓ Bukti pembayaran (struk/invoice asli)
            ✓ Persetujuan atasan langsung

            Pengajuan setelah deadline tidak akan diproses pada periode ini dan akan dimasukkan ke periode berikutnya.

            Silakan hubungi kami jika ada pertanyaan.

            Salam,
            Rina Kusuma
            Tim Akuntansi
            """,
            receivedAt: DateTime.now().subtract(Duration(days: 1, hours: 5, minutes: 30)),
            attachments: ["form-reimburse-v3.xlsx"]
        ),
    ]

    func fetchInbox() async {
        isLoading = true
        self.error = nil

        do {
            try await Task { try await Task.sleep(for: .milliseconds(900)) }.value
            emails = InboxViewModel.dummyEmails
        } catch {
            self.error = "Gagal memuat inbox. Periksa koneksi Anda."
        }
        isLoading = false
    }

    func markAsRead(_ id: String) {
        if let idx = emails.firstIndex(where: { $0.id == id }), !emails[idx].isRead {
            emails[idx] = emails[idx].copyWith(isRead: true)
        }
    }
}
