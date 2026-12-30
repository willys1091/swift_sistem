import SwiftUI
import UIKit

private let kBillFilesSource = ["pdf", "doc", "docx", "xls", "xlsx", "jpg", "jpeg", "png"]

func billIcon(_ ext: String) -> IconData {
    if ext == "pdf" { return Icons.picture_as_pdf_rounded }
    if kBillImageExtensions.contains(ext) { return Icons.image_rounded }
    if ext == "doc" || ext == "docx" { return Icons.description_rounded }
    if ext == "xls" || ext == "xlsx" { return Icons.table_chart_rounded }
    return Icons.insert_drive_file_rounded
}

func billColor(_ ext: String, _ fallback: Color) -> Color {
    if ext == "pdf" { return Color(hex: 0xFFE53935) }
    if kBillImageExtensions.contains(ext) { return Color(hex: 0xFF00897B) }
    if ext == "doc" || ext == "docx" { return Color(hex: 0xFF1565C0) }
    if ext == "xls" || ext == "xlsx" { return Color(hex: 0xFF2E7D32) }
    return fallback
}

func launchBillUrl(_ url: String) async -> Bool {
    guard let uri = URL(string: url) else { return false }
    return await UrlHelper.launchUrl(uri)
}

@MainActor
func openBillUrl(_ url: String) async {
    let mounted = AppRouter.shared.mountedCheck()
    let opened = await launchBillUrl(url)
    if !opened && mounted() {
        CustomSnackbar.show(message: L10n.filesOpenError, type: .error)
    }
}

private enum BillSource {
    case gallery, files
}

@MainActor
func pickBillFile() async -> (BillUpload?, String?) {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    let source = await Presenter.showModalBottomSheet(
        backgroundColor: .clear,
        useSafeArea: true,
        topRadius: 0
    ) {
        BillSourceSheet()
    } as? BillSource
    guard let source else { return (nil, nil) }
    let result = source == .gallery
        ? await FilePicker.pickFiles(type: .image)
        : await FilePicker.pickFiles(type: .custom(kBillFilesSource))
    guard let file = result?.first else { return (nil, nil) }
    if let issue = checkBillFile(file.name, file.size) { return (nil, billFileIssueMessage(issue)) }
    return (BillUpload(path: file.path, name: file.name, size: file.size), nil)
}

private struct BillSourceSheet: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.safeBottom) private var safeBottom

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Colors.white24 : AppColors.grey300)
                .frame(width: 40, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 14)
            Text(L10n.financeBillAdd)
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: isDark ? Colors.white : AppColors.textPrimary))
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 16)
            BillSourceOption(
                icon: Icons.photo_library_rounded,
                color: Color(hex: 0xFF00897B),
                label: L10n.filesPickGallery,
                subtitle: L10n.filesPickGalleryDesc,
                onTap: { modal?.pop(BillSource.gallery) }
            )
            Spacer().frame(height: 10)
            BillSourceOption(
                icon: Icons.folder_rounded,
                color: AppColors.primary,
                label: L10n.filesPickFiles,
                subtitle: L10n.financeBillPickFilesDesc,
                onTap: { modal?.pop(BillSource.files) }
            )
        }
        .padding(EdgeInsets.fromLTRB(20, 10, 20, 20 + safeBottom))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22)
                .fill(isDark ? AppColors.darkSurface : AppColors.surface)
        )
    }
}

private struct BillSourceOption: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let color: Color
    let label: String
    let subtitle: String
    let onTap: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        InkWell(radius: 14, onTap: onTap) {
            HStack(spacing: 0) {
                Icon(icon, size: 22, color: AppGlass.of(colorScheme).accentInk(color))
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(color.withValues(alpha: 0.12)))
                Spacer().frame(width: 14)
                VStack(alignment: .leading, spacing: 0) {
                    Text(label)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white : AppColors.textPrimary))
                    Spacer().frame(height: 2)
                    Text(subtitle)
                        .style(TextStyle(fontSize: AppFontSize.small, color: isDark ? Colors.white54 : AppColors.textSecondary))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white38 : AppColors.textDisabled)
            }
            .padding(.symmetric(horizontal: 16, vertical: 14))
            .padding(1)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(isDark ? Color.white.withValues(alpha: 0.1) : AppColors.grey200, lineWidth: 1)
            )
        }
    }
}

private struct BillFieldState {
    let icon: IconData
    let iconColor: Color
    let title: String
    let subtitle: String
    let hasFile: Bool
    let tapOpens: Bool
}

struct BillAttachmentField: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let accent: Color
    let picked: BillUpload?
    let currentName: String?
    let currentUrl: String?
    let canRemoveCurrent: Bool
    let removedNotice: Bool
    let enabled: Bool
    let errorText: String?
    let fillColor: Color?
    let onPicked: (BillUpload) -> Void
    let onRemove: () -> Void

    @State private var picking = false
    @State private var localError: String?

    init(
        label: String,
        accent: Color,
        picked: BillUpload? = nil,
        currentName: String? = nil,
        currentUrl: String? = nil,
        canRemoveCurrent: Bool = false,
        removedNotice: Bool = false,
        enabled: Bool = true,
        errorText: String? = nil,
        fillColor: Color? = nil,
        onPicked: @escaping (BillUpload) -> Void,
        onRemove: @escaping () -> Void
    ) {
        self.label = label
        self.accent = accent
        self.picked = picked
        self.currentName = currentName
        self.currentUrl = currentUrl
        self.canRemoveCurrent = canRemoveCurrent
        self.removedNotice = removedNotice
        self.enabled = enabled
        self.errorText = errorText
        self.fillColor = fillColor
        self.onPicked = onPicked
        self.onRemove = onRemove
    }

    private var shownError: String? { localError ?? errorText }

    private func pick() async {
        if picking { return }
        picking = true
        let (file, error) = await pickBillFile()
        picking = false
        if file != nil || error != nil { localError = error }
        if let file { onPicked(file) }
    }

    private func open() async {
        let opened: Bool
        if let picked {
            opened = await OpenFilex.open(picked.path).type == .done
        } else if let currentUrl {
            opened = await launchBillUrl(currentUrl)
        } else {
            return
        }
        localError = opened ? nil : L10n.filesOpenError
    }

    private func remove() {
        localError = nil
        onRemove()
    }

    private func fieldState() -> BillFieldState {
        let current = picked == nil ? currentName : nil
        guard picked != nil || current != nil else {
            return BillFieldState(
                icon: Icons.attach_file_rounded,
                iconColor: AppGlass.of(colorScheme).accentInk(accent),
                title: L10n.financeBillAdd,
                subtitle: L10n.financeBillHint(kBillMaxLabel),
                hasFile: false,
                tapOpens: false
            )
        }
        let ext = billExtension(picked?.name ?? currentUrl ?? current ?? "")
        let type = ext.isEmpty ? L10n.financeBill : ext.uppercased()
        if let picked {
            return BillFieldState(
                icon: billIcon(ext),
                iconColor: AppGlass.of(colorScheme).accentInk(billColor(ext, accent)),
                title: picked.name,
                subtitle: L10n.financeBillNewFile(formatBillSize(picked.size)),
                hasFile: true,
                tapOpens: true
            )
        }
        return BillFieldState(
            icon: billIcon(ext),
            iconColor: AppGlass.of(colorScheme).accentInk(billColor(ext, accent)),
            title: L10n.financeBillCurrent,
            subtitle: currentUrl != nil ? L10n.financeBillTapToOpen(type) : type,
            hasFile: true,
            tapOpens: currentUrl != nil
        )
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let fg = isDark ? Color.white : AppColors.textPrimary
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        let state = fieldState()
        let isEnabled = enabled && !picking
        let error = shownError
        let openAction: () -> Void = { Task { await open() } }
        let pickAction: () -> Void = { Task { await pick() } }
        let tapAction: (() -> Void)? = state.hasFile ? (state.tapOpens ? openAction : nil) : pickAction
        let onTap: (() -> Void)? = isEnabled ? tapAction : nil
        let onReplace: (() -> Void)? = isEnabled ? pickAction : nil
        let onRemoveTap: (() -> Void)? = isEnabled ? { remove() } : nil

        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: isDark ? Colors.white60 : AppColors.textSecondary))
            Spacer().frame(height: 6)
            InkWell(radius: 12, onTap: onTap) {
                HStack(spacing: 0) {
                    Icon(state.icon, size: 21, color: state.iconColor)
                        .frame(width: 40, height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(state.iconColor.withValues(alpha: isDark ? 0.22 : 0.12))
                        )
                    Spacer().frame(width: 12)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(state.title)
                            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: state.hasFile ? fg : AppGlass.of(colorScheme).textInk(accent)))
                            .lineLimit(1)
                        Spacer().frame(height: 2)
                        Text(state.subtitle)
                            .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if state.hasFile {
                        IconButtonView(
                            icon: Icons.swap_horiz_rounded,
                            size: 22,
                            color: AppGlass.of(colorScheme).accentInk(accent),
                            tooltip: L10n.financeBillReplace,
                            onPressed: onReplace
                        )
                        if picked != nil || canRemoveCurrent {
                            IconButtonView(
                                icon: Icons.close_rounded,
                                size: 20,
                                color: AppColors.error,
                                tooltip: L10n.financeBillRemove,
                                onPressed: onRemoveTap
                            )
                        }
                    } else {
                        Group {
                            if picking {
                                CircularProgressIndicator(color: AppGlass.of(colorScheme).accentInk(accent), strokeWidth: 2.2, size: 20)
                                    .frame(width: 20, height: 20)
                            } else {
                                Icon(Icons.add_rounded, color: AppGlass.of(colorScheme).accentInk(accent))
                            }
                        }
                        .padding(.horizontal, 10)
                    }
                }
                .padding(EdgeInsets.fromLTRB(12, 10, 4, 10))
                .padding(1)
                .frame(minHeight: 64)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(fillColor ?? (isDark ? Color.white.withValues(alpha: 0.04) : AppColors.surface))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(
                            error != nil ? AppColors.error : (isDark ? Color.white.withValues(alpha: 0.08) : AppColors.grey200),
                            lineWidth: 1
                        )
                )
            }
            if let error {
                Text(error)
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).sheetAccentInk(AppColors.error)))
                    .padding(EdgeInsets.fromLTRB(12, 6, 12, 0))
            } else if removedNotice && picked == nil {
                Text(L10n.financeBillRemovedNotice)
                    .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                    .padding(EdgeInsets.fromLTRB(12, 6, 12, 0))
            }
        }
        .onChange(of: shownError) { _, value in
            if let value { AccessibilityNotification.Announcement(value).post() }
        }
    }
}

struct BillAttachmentTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let url: String
    let accent: Color

    var body: some View {
        let isDark = colorScheme == .dark
        let muted = isDark ? Colors.white54 : AppColors.textSecondary
        let ext = billExtension(url)
        let color = AppGlass.of(colorScheme).accentInk(billColor(ext, accent))
        // Kartu kaca yang sama dengan kartu lain di layar detail (dulu kotak pekat).
        // Padding 15 = 14 + garis tepi 1 yang dulu, supaya ukuran kartunya tetap.
        GlassSurface(padding: EdgeInsets.all(14), borderRadius: .circular(14), onTap: { Task { await openBillUrl(url) } }) {
            HStack(spacing: 0) {
                Icon(billIcon(ext), size: 21, color: color)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(color.withValues(alpha: isDark ? 0.22 : 0.12)))
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text(L10n.financeBill.uppercased())
                        .style(TextStyle(fontSize: AppFontSize.caption, fontWeight: .w700, color: muted, letterSpacing: 0.8))
                    Spacer().frame(height: 2)
                    Text(L10n.financeBillView)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                    if !ext.isEmpty {
                        Spacer().frame(height: 2)
                        Text(ext.uppercased())
                            .style(TextStyle(fontSize: AppFontSize.small, color: muted))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Icon(Icons.open_in_new_rounded, size: 20, color: AppGlass.of(colorScheme).accentInk(accent))
            }
        }
    }
}
