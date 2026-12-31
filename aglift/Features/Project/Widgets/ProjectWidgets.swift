import SwiftUI

func projectStatusColor(_ status: String) -> Color {
    let s = status.lowercased()
    if s.contains("not started") { return AppColors.textSecondary }
    if s.contains("active") || s.contains("progress") { return AppColors.primary }
    if s.contains("complet") || s.contains("finish") { return AppColors.success }
    if s.contains("hold") { return AppColors.warning }
    if s.contains("cancel") { return AppColors.error }
    return AppColors.primary
}

func projectStatusLabel(_ status: String) -> String {
    let s = status.lowercased()
    if s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "—" }
    if s.contains("not started") { return L10n.projectStatusNotStarted }
    if s.contains("in progress") { return L10n.projectStatusInProgress }
    if s.contains("on hold") { return L10n.projectStatusOnHold }
    if s.contains("complet") || s.contains("finish") { return L10n.projectStatusCompleted }
    if s.contains("cancel") { return L10n.projectStatusCancelled }
    return status
}

/// Teks chip status: di tema terang warna yang terlalu muda (kuning "Ditahan",
/// hijau "Selesai") digelapkan sampai >= 4.5:1 di atas tint-nya, sama dengan
/// AppGlass.chipInk; ungu "Berjalan" tidak berubah.
func projectStatusTextColor(_ status: String, _ isDark: Bool) -> Color {
    if isDark { return AppGlass.onDarkGlass(projectStatusColor(status)) }
    return AppGlass.onLightGlass(projectStatusColor(status), maxLuminance: 0.15)
}

// Header detail project memakai navy dashboard; status cukup jadi titik di
// badge. Warna di bawah dipilih supaya tetap terbaca di atas navy.
func projectStatusDotColor(_ status: String) -> Color {
    let s = status.lowercased()
    if s.contains("not started") { return Color(hex: 0xFFB8D2EC) }
    if s.contains("hold") { return Color(hex: 0xFFFFC107) }
    if s.contains("complet") || s.contains("finish") { return Color(hex: 0xFF66BB6A) }
    if s.contains("cancel") { return Color(hex: 0xFFEF5350) }
    // "Berjalan" = ungu merek seperti di daftar proyek, dicerahkan (#ADA4E4)
    // supaya titiknya >= 3:1 di atas badge header navy.
    return AppGlass.onDarkGlass(AppColors.primary, minLuminance: 0.40)
}

func projectProgressColor(_ pct: Int, overdue: Bool = false) -> Color {
    if pct >= 100 { return AppColors.success }
    if overdue { return AppColors.error }
    return AppColors.primary
}

func showProjectDeleteDialog(project: ProjectModel, provider: ProjectViewModel, onDeleted: (() -> Void)? = nil) {
    let isMounted = AppRouter.shared.mountedCheck()
    Task {
        await Presenter.showDialog {
            ProjectDeleteDialog(project: project, provider: provider, onDeleted: onDeleted, isMounted: isMounted)
        }
    }
}

private struct ProjectDeleteDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    let project: ProjectModel
    let provider: ProjectViewModel
    let onDeleted: (() -> Void)?
    let isMounted: () -> Bool

    var body: some View {
        let isDark = colorScheme == .dark
        AlertDialogView(backgroundColor: AppGlass.of(colorScheme).dialog, radius: 16) {
            Text(L10n.projectDeleteConfirmTitle)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
        } content: {
            Text(L10n.projectDeleteConfirmBody)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2, height: 1.5))
        } actions: {
            ProjectDialogTextButton(onPressed: { modal?.pop() }) {
                Text(L10n.cancel).style(TextStyle(color: AppGlass.of(colorScheme).ink2))
            }
            ElevatedButtonView(
                backgroundColor: AppColors.error,
                foregroundColor: .white,
                minHeight: 48,
                radius: 10,
                padding: EdgeInsets.symmetric(horizontal: 24),
                fullWidth: true,
                elevation: 0,
                onPressed: {
                    modal?.pop()
                    Task {
                        let (ok, err) = await provider.deleteProject(project.id)
                        guard isMounted() else { return }
                        Fluttertoast.showToast(
                            msg: ok ? L10n.projectDeleteSuccess : (err ?? L10n.projectDeleteFailure),
                            backgroundColor: ok ? AppColors.successStrong : AppColors.errorStrong,
                            textColor: .white
                        )
                        if ok { onDeleted?() }
                    }
                }
            ) {
                Text(L10n.delete).style(TextStyle(fontWeight: .w700))
            }
        }
    }
}

private struct ProjectDialogTextButton<Label: View>: View {
    let onPressed: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        TextButtonView(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minHeight: 40,
            radius: 20,
            onPressed: onPressed
        ) {
            label().frame(minWidth: 40)
        }
        .frame(minHeight: 48)
    }
}

struct ProjectSectionCard<Content: View>: View {
    let isDark: Bool
    var padding: EdgeInsets = .all(16)
    var onTap: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        GlassSurface(padding: padding, width: .infinity, borderRadius: .circular(14), alignment: .leading, onTap: onTap) {
            content()
        }
    }
}

struct ProjectSectionLabel: View {
    let label: String
    let isDark: Bool

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white70 : AppColors.textSecondary))
    }
}

/// Judul kartu yang seragam: ikon + label + isi kanan opsional.
struct ProjectSectionHeader: View {
    let icon: IconData
    let label: String
    let isDark: Bool
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: 0) {
            Icon(icon, size: 15, color: AppGlass.of(isDark ? .dark : .light).ink2)
            Spacer().frame(width: 6)
            ProjectSectionLabel(label: label, isDark: isDark)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let trailing { trailing }
        }
    }
}

/// Baris info: ikon + label + nilai rata kanan (gaya baris info detail tugas).
struct ProjectInfoRow: View {
    let icon: IconData
    let label: String
    var value: String? = nil
    let isDark: Bool
    var valueColor: Color? = nil
    var onTap: (() -> Void)? = nil
    var valueWidget: AnyView? = nil

    var body: some View {
        let glass = AppGlass.of(isDark ? .dark : .light)
        let row = HStack(alignment: .center, spacing: 0) {
            Icon(icon, size: 18, color: isDark ? glass.accentInk(AppColors.primary) : AppColors.primary.withValues(alpha: 0.7))
            Spacer().frame(width: 12)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2))
                .fixedSize(horizontal: true, vertical: false)
            Spacer().frame(width: 12)
            Group {
                if let valueWidget {
                    valueWidget
                } else {
                    Text(value ?? "")
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: valueColor ?? glass.ink))
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 12)
        if let onTap {
            row.contentShape(Rectangle()).pressable(action: onTap)
        } else {
            row
        }
    }
}

/// Chip sisa hari / terlambat di baris tenggat kepala navy.
struct ProjectDeadlineChip: View {
    let deadline: DateTime

    var body: some View {
        let diff = projectDeadlineDayDiff(deadline)
        let isLate = diff < 0
        let label = isLate
            ? L10n.projectDaysLate(-diff)
            : (diff == 0 ? L10n.projectToday : L10n.projectDaysLeft(diff))
        let borderWidth: CGFloat = isLate ? 1 : 0
        HStack(spacing: 0) {
            if isLate {
                Icon(Icons.warning_amber_rounded, size: 12, color: .white)
                Spacer().frame(width: 4)
            }
            Text(label).style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: .white)).fixedSize()
        }
        .padding(EdgeInsets.symmetric(horizontal: 8 + borderWidth, vertical: 2 + borderWidth))
        .background(RoundedRectangle(cornerRadius: 8).fill(isLate ? Colors.red.withValues(alpha: 0.25) : Color.white.withValues(alpha: 0.15)))
        .overlay {
            if isLate {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.white.withValues(alpha: 0.4), lineWidth: 1)
            }
        }
    }
}

struct ProjectEmptyTab: View {
    let icon: IconData
    let label: String
    let desc: String
    let isDark: Bool

    var body: some View {
        VStack(spacing: 0) {
            Icon(icon, size: 36, color: AppColors.primary.withValues(alpha: 0.5))
                .frame(width: 72, height: 72)
                .background(Circle().fill(AppColors.primary.withValues(alpha: 0.08)))
            Spacer().frame(height: 16)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: isDark ? .white : AppColors.textPrimary))
            Spacer().frame(height: 8)
            Text(desc)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2, height: 1.5))
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ProjectMenuEntry: View {
    let icon: IconData
    let label: String
    let color: Color
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Icon(icon, size: 16, color: AppGlass.of(isDark ? .dark : .light).accentInk(color))
            Spacer().frame(width: 10)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? .white : AppColors.textPrimary))
        }
    }
}
