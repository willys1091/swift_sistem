import Foundation

enum AppStatus {
    static let active = "active"
    static let inactive = "inactive"
    static let pending = "pending"
    static let approved = "approved"
    static let rejected = "rejected"
    static let cancelled = "cancelled"
    static let completed = "completed"

    static func label(_ status: String) -> String {
        switch status.lowercased() {
        case active: return "Aktif"
        case inactive: return "Tidak Aktif"
        case pending: return "Menunggu"
        case approved: return "Disetujui"
        case rejected: return "Ditolak"
        case cancelled: return "Dibatalkan"
        case completed: return "Selesai"
        default: return status
        }
    }
}
