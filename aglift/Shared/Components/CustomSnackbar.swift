import SwiftUI

enum SnackbarType {
    case success, error, warning, info
}

enum CustomSnackbar {
    static func show(message: String, type: SnackbarType = .info, duration: Double = 3) {
        let (color, icon): (Color, IconData) = {
            switch type {
            case .success: return (AppColors.successStrong, Icons.check_circle_rounded)
            case .error: return (AppColors.errorStrong, Icons.error_rounded)
            case .warning: return (AppColors.warningStrong, Icons.warning_rounded)
            case .info: return (AppColors.primary, Icons.info_rounded)
            }
        }()
        ScaffoldMessenger.shared.clearSnackBars()
        ScaffoldMessenger.shared.showSnackBar(SnackBar(backgroundColor: color, duration: duration) {
            HStack(spacing: 12) {
                Icon(icon, size: 20, color: .white)
                Text(message).style(color: .white).frame(maxWidth: .infinity, alignment: .leading)
            }
        })
    }
}
