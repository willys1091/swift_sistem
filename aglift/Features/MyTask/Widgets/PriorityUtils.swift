import SwiftUI

enum PriorityUtils {
    static func colorOf(_ priority: String) -> Color {
        switch priority.lowercased() {
        case "low": return AppColors.success
        case "medium": return AppColors.info
        case "high": return Color(hex: 0xFFF57C00)
        case "urgent": return AppColors.error
        default: return AppColors.textSecondary
        }
    }

    static func statusColorOf(_ slug: String?) -> Color {
        guard let slug else { return AppColors.textSecondary }
        let s = slug.lowercased()
        if s.contains("incomplete") { return AppColors.textSecondary }
        if s.contains("cancel") { return AppColors.error }
        if s.contains("hold") { return Color(hex: 0xFF8D6E63) }
        if s.contains("complete") || s.contains("done") || s.contains("finish") {
            return AppColors.success
        }
        if s.contains("progress") || s.contains("doing") { return Color(hex: 0xFFF57C00) }
        if s.contains("review") { return AppColors.purple }
        return AppColors.info
    }

    static func labelOf(_ priority: String) -> String {
        switch priority.lowercased() {
        case "low": return L10n.priorityLow
        case "medium": return L10n.priorityMedium
        case "high": return L10n.priorityHigh
        case "urgent": return L10n.priorityUrgent
        default: return priority
        }
    }

    static func columnLabel(_ name: String) -> String {
        switch name.trimmingCharacters(in: .whitespaces).lowercased() {
        case "created": return L10n.taskColumnCreated
        case "incomplete": return L10n.taskColumnIncomplete
        case "to do", "todo", "to_do": return L10n.taskColumnToDo
        case "doing": return L10n.taskColumnDoing
        case "review": return L10n.taskColumnReview
        case "completed": return L10n.taskColumnCompleted
        case "on hold", "on_hold": return L10n.taskColumnOnHold
        case "cancelled", "canceled": return L10n.taskColumnCancelled
        default: return name
        }
    }

    static func iconOf(_ priority: String) -> IconData {
        switch priority.lowercased() {
        case "low": return Icons.arrow_downward_rounded
        case "medium": return Icons.remove_rounded
        case "high": return Icons.arrow_upward_rounded
        default: return Icons.flag_rounded
        }
    }
}
