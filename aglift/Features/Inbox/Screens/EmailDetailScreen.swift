import SwiftUI

struct EmailDetailScreen: View {
    let email: EmailModel

    @Environment(InboxViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme

    @State private var didInit = false

    var body: some View {
        let isDark = colorScheme == .dark
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                CustomAppBar(
                    title: L10n.emailDetail,
                    actions: {
                        TextButtonView(
                            padding: EdgeInsets.fromLTRB(12, 8, 16, 8),
                            onPressed: {
                                ScaffoldMessenger.shared.showSnackBar(
                                    SnackBar(behavior: .floating) {
                                        Text(L10n.inboxSynologyNotConfigured).style(nil)
                                    }
                                )
                            }
                        ) {
                            HStack(spacing: 8) {
                                Icon(Icons.open_in_new_rounded, size: 16, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                                Text(L10n.inboxSynology)
                                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: AppGlass.of(colorScheme).textInk(AppColors.primary)))
                            }
                        }
                        .frame(minHeight: 48)
                    }
                )
            },
            body: {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        EmailHeaderCard(email: email, isDark: isDark)
                        Spacer().frame(height: 16)

                        if email.attachments.isNotEmpty {
                            EmailAttachmentsSection(attachments: email.attachments, isDark: isDark)
                            Spacer().frame(height: 16)
                        }

                        EmailBodySection(bodyText: email.body, isDark: isDark)
                    }
                    .padding(EdgeInsets.fromLTRB(16, 16, 16, 32))
                }
            }
        )
        .onAppear {
            guard !didInit else { return }
            didInit = true
            provider.markAsRead(email.id)
        }
    }
}

private struct EmailHeaderCard: View {
    let email: EmailModel
    let isDark: Bool

    var body: some View {
        GlassSurface(padding: .all(20), borderRadius: .circular(16)) {
        VStack(alignment: .leading, spacing: 0) {
            Text(email.subject)
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary, height: 1.3))
            Spacer().frame(height: 16)

            HStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [AppColors.primaryLight, AppColors.primaryDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text(email.fromName.isNotEmpty ? email.fromName[0].uppercased() : "?")
                        .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: Colors.white))
                }
                .frame(width: 42, height: 42)
                Spacer().frame(width: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text(email.fromName)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: isDark ? Colors.white : AppColors.textPrimary))
                    Spacer().frame(height: 2)
                    Text(email.fromEmail)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer().frame(height: 14)

            FDivider(height: 1, color: AppGlass.of(isDark ? .dark : .light).sep)
            Spacer().frame(height: 12)

            HStack(spacing: 0) {
                Icon(Icons.schedule_rounded, size: 14, color: AppColors.textDisabled)
                Spacer().frame(width: 6)
                Text(DateFormat("EEEE, d MMMM yyyy — HH:mm", "id_ID").format(email.receivedAt))
                    .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct EmailAttachmentsSection: View {
    let attachments: [String]
    let isDark: Bool

    private func iconForFile(_ name: String) -> IconData {
        let ext = (name.components(separatedBy: ".").last ?? name).lowercased()
        switch ext {
        case "pdf": return Icons.picture_as_pdf_rounded
        case "xlsx", "xls": return Icons.table_chart_rounded
        case "docx", "doc": return Icons.description_rounded
        case "jpg", "jpeg", "png": return Icons.image_rounded
        default: return Icons.attach_file_rounded
        }
    }

    private func colorForFile(_ name: String) -> Color {
        let ext = (name.components(separatedBy: ".").last ?? name).lowercased()
        switch ext {
        case "pdf": return AppColors.error
        case "xlsx", "xls": return AppColors.success
        case "docx", "doc": return AppColors.info
        case "jpg", "jpeg", "png": return AppColors.warning
        default: return AppColors.textSecondary
        }
    }

    var body: some View {
        GlassSurface(padding: .all(16), borderRadius: .circular(16)) {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Icon(Icons.attach_file_rounded, size: 14, color: AppGlass.of(isDark ? .dark : .light).ink2)
                Spacer().frame(width: 6)
                Text(L10n.inboxAttachmentCount(attachments.count))
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).ink2))
            }
            Spacer().frame(height: 12)
            Wrap(spacing: 8, runSpacing: 8) {
                ForEach(Array(attachments.enumerated()), id: \.offset) { _, file in
                    let color = colorForFile(file)
                    HStack(spacing: 0) {
                        Icon(iconForFile(file), size: 15, color: color)
                        Spacer().frame(width: 6)
                        Text(file)
                            .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w500, color: color))
                    }
                    .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 8))
                    .padding(1)
                    .background(RoundedRectangle(cornerRadius: 10).fill(color.withValues(alpha: 0.08)))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(color.withValues(alpha: 0.25), lineWidth: 1))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct EmailBodySection: View {
    let bodyText: String
    let isDark: Bool

    var body: some View {
        GlassSurface(padding: .all(20), width: .infinity, borderRadius: .circular(16)) {
            Text(bodyText)
                .style(TextStyle(fontSize: AppFontSize.body, color: isDark ? Colors.white.withValues(alpha: 0.85) : AppColors.textPrimary, height: 1.7))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
