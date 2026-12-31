import SwiftUI

let subTaskFileExtColors: [String: Color] = [
    "pdf": Color(hex: 0xFFE53935),
    "doc": Color(hex: 0xFF1565C0),
    "docx": Color(hex: 0xFF1565C0),
    "xls": Color(hex: 0xFF2E7D32),
    "xlsx": Color(hex: 0xFF2E7D32),
    "ppt": Color(hex: 0xFFE64A19),
    "pptx": Color(hex: 0xFFE64A19),
    "jpg": Color(hex: 0xFF00897B),
    "jpeg": Color(hex: 0xFF00897B),
    "png": Color(hex: 0xFF00897B),
    "gif": Color(hex: 0xFF00897B),
    "webp": Color(hex: 0xFF00897B),
    "zip": Color(hex: 0xFF6A1B9A),
    "rar": Color(hex: 0xFF6A1B9A),
    "mp4": Color(hex: 0xFFAD1457),
    "mp3": Color(hex: 0xFFAD1457),
    "txt": Color(hex: 0xFF546E7A),
]

func subTaskFileExtColor(_ ext: String) -> Color {
    subTaskFileExtColors[ext] ?? AppColors.textSecondary
}

func subTaskFileExtIcon(_ ext: String) -> IconData {
    if ext == "pdf" { return Icons.picture_as_pdf_rounded }
    if ["jpg", "jpeg", "png", "gif", "webp"].contains(ext) {
        return Icons.image_rounded
    }
    if ["mp4", "mov", "avi"].contains(ext) { return Icons.videocam_rounded }
    if ["mp3", "wav", "aac"].contains(ext) { return Icons.audiotrack_rounded }
    if ["zip", "rar", "7z"].contains(ext) { return Icons.folder_zip_rounded }
    if ["doc", "docx"].contains(ext) { return Icons.description_rounded }
    if ["xls", "xlsx"].contains(ext) { return Icons.table_chart_rounded }
    if ["ppt", "pptx"].contains(ext) { return Icons.slideshow_rounded }
    return Icons.insert_drive_file_rounded
}

private func subTaskFileMeta(_ file: TaskFileModel) -> String? {
    guard !file.displaySize.isEmpty || file.uploadedBy != nil || file.createdAt != nil else { return nil }
    var parts: [String] = []
    if !file.displaySize.isEmpty { parts.append(file.displaySize) }
    if let uploadedBy = file.uploadedBy { parts.append(uploadedBy.name) }
    if let createdAt = file.createdAt {
        parts.append(DateFormat("d MMM, HH:mm", AppDateFormatter.localeTag).format(createdAt))
    }
    return parts.joined(separator: " · ")
}

struct SubTaskFileItem: View {
    @Environment(\.colorScheme) private var colorScheme
    let file: TaskFileModel
    let isDark: Bool
    var onTap: (() async -> Void)? = nil
    let onDelete: (() -> Void)?

    @State private var isLoading = false

    private var iconColor: Color {
        if file.isExternalLink { return AppColors.info }
        if file.isQueued { return AppColors.warning }
        if file.isFailed { return AppColors.error }
        return subTaskFileExtColor(file.fileExtension)
    }

    private var icon: IconData {
        if file.isExternalLink { return Icons.link_rounded }
        return subTaskFileExtIcon(file.fileExtension)
    }

    private func handleTap() async {
        guard let onTap, !isLoading else { return }
        isLoading = true
        await onTap()
        isLoading = false
    }

    var body: some View {
        let content = card.padding(.only(bottom: 8))
        if onTap == nil {
            content
        } else {
            InkWell(radius: 10, onTap: isLoading ? nil : { Task { await handleTap() } }) {
                content
            }
        }
    }

    private var card: some View {
        let iconColor = iconColor
        let glass = AppGlass.of(colorScheme)
        return HStack(spacing: 0) {
            if file.isImage {
                CachedNetworkImage(
                    imageUrl: file.fileUrl!,
                    contentMode: .fill,
                    httpHeaders: {
                        let token = AppDependencies.shared.storage.getToken()
                        return token != nil ? ["Authorization": "Bearer \(token!)"] : [String: String]()
                    }(),
                    placeholder: {
                        Icon(icon, size: 17, color: iconColor)
                            .frame(width: 34, height: 34)
                            .background(iconColor.withValues(alpha: 0.12))
                    },
                    errorWidget: {
                        Icon(icon, size: 17, color: iconColor)
                            .frame(width: 34, height: 34)
                            .background(iconColor.withValues(alpha: 0.12))
                    }
                )
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                ZStack {
                    if file.isQueued {
                        CircularProgressIndicator(color: iconColor, strokeWidth: 2, size: 16)
                    } else {
                        Icon(icon, size: 17, color: iconColor)
                    }
                }
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 8).fill(iconColor.withValues(alpha: 0.12)))
            }
            Spacer().frame(width: 10)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    if !file.isExternalLink && !file.fileExtension.isEmpty && file.isSuccess {
                        SubTaskExtBadge(ext: file.fileExtension.uppercased(), color: iconColor)
                        Spacer().frame(width: 6)
                    }
                    Text(file.displayName)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w500,
                            color: file.isQueued
                                ? AppColors.textDisabled
                                : isDark ? .white : AppColors.textPrimary
                        ))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if file.isQueued {
                        SubTaskStBadge(label: L10n.filesStatusQueued, color: AppColors.warning)
                    }
                    if file.isFailed {
                        SubTaskStBadge(label: L10n.filesStatusFailed, color: AppColors.error)
                    }
                    if isLoading {
                        CircularProgressIndicator(
                            color: glass.ink2,
                            strokeWidth: 1.5,
                            size: 12
                        )
                        .padding(.only(left: 4))
                    } else if onTap != nil && file.isSuccess {
                        Icon(
                            Icons.download_rounded,
                            size: 12,
                            color: glass.ink2
                        )
                        .padding(.only(left: 4))
                    }
                }
                if let meta = subTaskFileMeta(file) {
                    Spacer().frame(height: 2)
                    Text(meta)
                        .style(TextStyle(fontSize: AppFontSize.caption, color: glass.ink2))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onDelete {
                SubTaskCompactIconButton(
                    icon: Icons.delete_outline_rounded,
                    size: 16,
                    color: AppGlass.of(colorScheme).accentInk(AppColors.error),
                    onPressed: onDelete
                )
            }
        }
        .padding(.fromLTRB(10, 10, 6, 10))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(glass.inset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(
                    file.isFailed
                        ? AppColors.error.withValues(alpha: 0.35)
                        : file.isQueued
                            ? AppColors.warning.withValues(alpha: 0.35)
                            : glass.sep,
                    lineWidth: 1
                )
        )
    }
}

struct SubTaskFileCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let file: TaskFileModel
    let isDark: Bool
    var onTap: (() async -> Void)? = nil
    let onDelete: (() -> Void)?

    @State private var isLoading = false

    private func handleTap() async {
        guard let onTap, !isLoading else { return }
        isLoading = true
        await onTap()
        isLoading = false
    }

    var body: some View {
        let content = card.padding(.only(bottom: 8))
        if onTap == nil {
            content
        } else {
            InkWell(radius: 10, onTap: isLoading ? nil : { Task { await handleTap() } }) {
                content
            }
        }
    }

    private var card: some View {
        let ext = file.fileExtension
        let extColor = subTaskFileExtColor(ext)
        let extIcon = subTaskFileExtIcon(ext)
        let glass = AppGlass.of(colorScheme)

        return VStack(alignment: .leading, spacing: 0) {
            ZStack {
                ZStack {
                    if isLoading {
                        CircularProgressIndicator(color: extColor, strokeWidth: 2.5, size: 28)
                    } else {
                        Icon(extIcon, size: 34, color: extColor)
                    }
                }
                .frame(width: 68, height: 68)
                .background(Circle().fill(extColor.withValues(alpha: 0.12)))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 96)
            .background(extColor.withValues(alpha: 0.08))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))
            HStack(spacing: 0) {
                if !ext.isEmpty {
                    SubTaskExtBadge(ext: ext.uppercased(), color: extColor)
                    Spacer().frame(width: 6)
                }
                Text(file.displayName)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w500,
                        color: isDark ? .white : AppColors.textPrimary
                    ))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let onDelete {
                    SubTaskCompactIconButton(
                        icon: Icons.delete_outline_rounded,
                        size: 16,
                        color: AppGlass.of(colorScheme).accentInk(AppColors.error),
                        onPressed: onDelete
                    )
                }
            }
            .padding(.fromLTRB(10, 8, 6, 4))
            if let meta = subTaskFileMeta(file) {
                Text(meta)
                    .style(TextStyle(fontSize: AppFontSize.caption, color: glass.ink2))
                    .lineLimit(1)
                    .padding(.fromLTRB(10, 0, 10, 8))
            }
        }
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(glass.inset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(
                    glass.sep,
                    lineWidth: 1
                )
        )
    }
}

struct SubTaskExtBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let ext: String
    let color: Color

    var body: some View {
        Text(ext.count > 4 ? String(ext.prefix(4)) : ext)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w800, color: AppGlass.of(colorScheme).chipInk(color), letterSpacing: 0.3))
            .padding(.symmetric(horizontal: 4, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 4).fill(color.withValues(alpha: 0.12)))
    }
}

struct SubTaskStBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(color)))
            .padding(.symmetric(horizontal: 4, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 5).fill(color.withValues(alpha: 0.12)))
            .padding(.only(left: 6))
    }
}

struct SubTaskFilePickBtn: View {
    let icon: IconData
    let color: Color
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 8, onTap: onTap) {
            Icon(icon, size: 18, color: AppGlass.of(isDark ? .dark : .light).accentInk(color))
                .padding(.all(8))
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(color.withValues(alpha: isDark ? 0.15 : 0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(color.withValues(alpha: 0.3), lineWidth: 1)
                )
        }
    }
}

struct SubTaskFileChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let name: String
    let isDark: Bool
    let onRemove: () -> Void

    var body: some View {
        let ink = AppGlass.of(colorScheme).chipInk(AppColors.primary)
        HStack(spacing: 0) {
            Icon(Icons.attach_file_rounded, size: 12, color: ink)
            Spacer().frame(width: 4)
            SubTaskMaxWidthLayout(maxWidth: 110) {
                Text(name)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w500, color: ink))
                    .lineLimit(1)
            }
            Spacer().frame(width: 2)
            Icon(Icons.close_rounded, size: 14, color: ink.withValues(alpha: 0.7))
                .tapZone { onRemove() }
        }
        .padding(.fromLTRB(8, 4, 4, 4))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(AppColors.primary.withValues(alpha: isDark ? 0.15 : 0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(AppColors.primary.withValues(alpha: 0.3), lineWidth: 1)
        )
        .padding(.only(right: 6))
    }
}

struct SubTaskAddFileSheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    @Environment(MyTaskViewModel.self) private var myTask
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    let isDark: Bool
    let taskId: Int
    let subTaskId: Int

    @State private var isBusy = false
    @State private var error: String?

    private func pick(_ type: FileType) async {
        let provider = myTask
        let modal = modal

        let result = await FilePicker.pickFiles(type: type, allowMultiple: true)
        guard let result, !result.isEmpty else { return }

        let files = result.map { (path: $0.path, name: $0.name) }

        if files.isEmpty { return }

        isBusy = true
        error = nil

        let (success, total, err) = await provider.uploadSubTaskFiles(taskId, subTaskId, files)

        if let modal, !modal.isShown { return }

        if let err, success == 0 {
            isBusy = false
            error = err
            return
        }

        modal?.pop()
        ScaffoldMessenger.shared.showSnackBar(SnackBar(
            backgroundColor: success == total ? AppColors.successStrong : AppColors.warningStrong,
            behavior: .floating
        ) {
            Text(L10n.filesUploadSuccess(success, total)).style(nil)
        })
    }

    var body: some View {
        let textColor = isDark ? Color.white : AppColors.textPrimary
        let subColor = AppGlass.of(colorScheme).ink2

        GlassSurface(
            padding: .fromLTRB(20, 16, 20, 32 + safeBottom),
            borderRadius: .vertical(top: 20),
            fill: AppGlass.of(colorScheme).sheet,
            blur: 30,
            elevated: false
        ) {
            VStack(alignment: .leading, spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isDark ? Colors.white24 : AppColors.grey200)
                    .frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity)
                Spacer().frame(height: 16)
                Text(L10n.filesAddFile)
                    .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w700, color: textColor))
                Spacer().frame(height: 20)
                if let error {
                    Text(error)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).chipInk(AppColors.error)))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.all(12))
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(AppColors.error.withValues(alpha: 0.08))
                        )
                    Spacer().frame(height: 12)
                }
                if isBusy {
                    VStack(spacing: 0) {
                        CircularProgressIndicator(color: AppColors.primary)
                        Spacer().frame(height: 12)
                        Text(L10n.filesUploading)
                            .style(TextStyle(fontSize: AppFontSize.body, color: subColor))
                    }
                    .padding(.symmetric(vertical: 20))
                    .frame(maxWidth: .infinity)
                } else {
                    SubTaskPickOption(
                        icon: Icons.photo_library_rounded,
                        color: Color(hex: 0xFF00897B),
                        label: L10n.filesPickGallery,
                        subtitle: L10n.filesPickGalleryDesc,
                        isDark: isDark,
                        onTap: { Task { await pick(.image) } }
                    )
                    Spacer().frame(height: 10)
                    SubTaskPickOption(
                        icon: Icons.folder_rounded,
                        color: AppColors.primary,
                        label: L10n.filesPickFiles,
                        subtitle: L10n.filesPickFilesDesc,
                        isDark: isDark,
                        onTap: { Task { await pick(.any) } }
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, viewInsetsBottom)
    }
}

struct SubTaskPickOption: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let color: Color
    let label: String
    let subtitle: String
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 14, onTap: onTap) {
            HStack(spacing: 0) {
                Icon(icon, size: 22, color: AppGlass.of(colorScheme).accentInk(color))
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(color.withValues(alpha: 0.12)))
                Spacer().frame(width: 14)
                VStack(alignment: .leading, spacing: 0) {
                    Text(label)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                    Spacer().frame(height: 2)
                    Text(subtitle)
                        .style(TextStyle(
                            fontSize: AppFontSize.small,
                            color: AppGlass.of(colorScheme).ink2
                        ))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppGlass.of(colorScheme).ink2
                )
            }
            .padding(.symmetric(horizontal: 16, vertical: 14))
            .padding(1)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        AppGlass.of(colorScheme).sep,
                        lineWidth: 1
                    )
            )
        }
    }
}

private struct SubTaskCompactIconButton: View {
    let icon: IconData
    let size: CGFloat
    let color: Color
    let onPressed: () -> Void

    var body: some View {
        Button(action: onPressed) {
            Icon(icon, size: size, color: color)
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(SubTaskCompactIconStyle(color: color))
    }
}

private struct SubTaskCompactIconStyle: ButtonStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(color.withValues(alpha: configuration.isPressed ? 0.1 : 0))
                    .frame(width: 32, height: 32)
            )
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct SubTaskMaxWidthLayout: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let width = min(proposal.width ?? .infinity, maxWidth)
        return child.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}
