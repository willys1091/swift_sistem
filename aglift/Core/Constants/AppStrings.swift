import Foundation

enum AppStrings {
    static let baseUrl: String = {
        #if DEBUG
        if let override = ProcessInfo.processInfo.environment["AGLIFT_BASE_URL"], !override.isEmpty {
            return override
        }
        #endif
        return "https://goblock.aglift.app/api"
    }()

    static let appName = "AGLIFT"
    static let appVersion = "1.0.0"

    static let navHome = "HOME"
    static let navNotification = "NOTIFIKASI"
    static let navAccount = "AKUN"

    static let seeAll = "Lihat Semua"
    static let noRecords = "Tidak ada data"
    static let loading = "Memuat..."
    static let retry = "Coba Lagi"
    static let cancel = "Batal"
    static let confirm = "Konfirmasi"
    static let save = "Simpan"
    static let delete = "Hapus"
    static let edit = "Edit"
    static let search = "Cari..."

    static let login = "Masuk"
    static let logout = "Keluar"
    static let email = "Email"
    static let password = "Password"
    static let forgotPassword = "Lupa Password?"

    static let errorNetwork = "Tidak ada koneksi internet. Silakan periksa jaringan Anda."
    static let errorServer = "Server sedang mengalami gangguan."
    static let errorUnauthorized = "Sesi Anda telah berakhir. Silakan login kembali."
    static let errorForbidden = "Akses ditolak. Anda tidak memiliki izin."
    static let errorNotFound = "Data tidak ditemukan."
    static let errorGeneral = "Terjadi kesalahan. Silakan coba lagi."

    static let telegramBotToken = "YOUR_BOT_TOKEN"
    static let telegramChatId = "YOUR_CHAT_ID"
}
