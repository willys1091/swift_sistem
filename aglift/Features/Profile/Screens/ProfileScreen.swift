import SwiftUI

struct ProfileScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(AuthViewModel.self) private var auth

    var body: some View {
        let isDark = colorScheme == .dark
        let entity = entityProvider.selectedEntity

        let name = entity?.userName ?? auth.currentUser?.name ?? "—"
        let email = entity?.userEmail ?? auth.currentUser?.email ?? "—"
        let role = auth.currentUser?.role
        let department = entity?.department
        let company = entity?.companyName

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.moreSectionAccount)
                    .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(height: 16)
                ProfileHeaderCard(
                    initials: Self.initials(name),
                    name: name,
                    subtitle: (role == nil || role!.isEmpty) ? email : "\(email) · \(role!)",
                    isDark: isDark
                )
                if department != nil || company != nil {
                    Spacer().frame(height: 24)
                    ProfileGroup(title: L10n.profileAccountInfo, isDark: isDark) {
                        if let department {
                            ProfileValueRow(icon: Icons.work_outline_rounded, label: L10n.profileDepartment, value: department, isDark: isDark)
                        }
                        if let company {
                            ProfileValueRow(icon: Icons.business_rounded, label: L10n.profileCompany, value: company, isDark: isDark)
                        }
                    }
                }
                Spacer().frame(height: 24)
                ProfileGroup(title: L10n.settingsTitle, isDark: isDark) {
                    ProfileRow(icon: Icons.lock_outline_rounded, color: Color(hex: 0xFF00897B), label: L10n.changePassword, isDark: isDark, onTap: { AppRouter.shared.push(ChangePasswordScreen()) }) {
                        ProfileChevron(isDark: isDark)
                    }
                    ProfileThemeRow(isDark: isDark)
                    ProfileLanguageRow(isDark: isDark)
                }
                Spacer().frame(height: 24)
                ProfileGroup(title: L10n.infoSectionTitle, isDark: isDark) {
                    ProfileRow(icon: Icons.help_outline_rounded, color: Color(hex: 0xFF2E7D32), label: L10n.faqTitle, isDark: isDark, onTap: { AppRouter.shared.push(FaqScreen()) }) {
                        ProfileChevron(isDark: isDark)
                    }
                    ProfileRow(icon: Icons.privacy_tip_outlined, color: Color(hex: 0xFFF57C00), label: L10n.privacyPolicy, isDark: isDark, onTap: { AppRouter.shared.push(LegalScreen(document: .privacyPolicy)) }) {
                        ProfileChevron(isDark: isDark)
                    }
                    ProfileRow(icon: Icons.description_outlined, color: Color(hex: 0xFF5C6BC0), label: L10n.termsConditions, isDark: isDark, onTap: { AppRouter.shared.push(LegalScreen(document: .termsConditions)) }) {
                        ProfileChevron(isDark: isDark)
                    }
                }
                Spacer().frame(height: 24)
                ProfileGroup(isDark: isDark) {
                    ProfileLogoutRow()
                }
            }
            .padding(EdgeInsets.fromLTRB(20, 16, 20, 96))
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.always)
        .scrollIndicators(.hidden)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }

    private static func initials(_ name: String) -> String {
        let parts = name.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        if parts.count >= 2 {
            let first = parts[0].first.map(String.init) ?? ""
            let second = parts[1].first.map(String.init) ?? ""
            return (first + second).uppercased()
        }
        return parts.first?.first.map { String($0).uppercased() } ?? "?"
    }
}

private extension View {
    func profileCard() -> some View {
        GlassSurface { self }
    }
}

private struct ProfileHeaderCard: View {
    let initials: String
    let name: String
    let subtitle: String
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Text(initials)
                .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w700, color: Colors.white, letterSpacing: 0.5))
                .frame(width: 56, height: 56)
                .background(
                    Circle()
                        .fill(LinearGradient(colors: [AppColors.primaryLight, AppColors.primaryDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .boxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 12, offset: .offset(0, 4))
                )
            Spacer().frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: isDark ? Colors.white : AppColors.textPrimary))
                    .lineLimit(1)
                Spacer().frame(height: 2)
                Text(subtitle)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .profileCard()
    }
}

private struct ProfileGroup<Content: View>: View {
    var title: String? = nil
    let isDark: Bool
    @ViewBuilder var content: Content

    var body: some View {
        let divColor = AppGlass.of(isDark ? .dark : .light).sep
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                Text(title)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: AppGlass.of(isDark ? .dark : .light).ink2))
                    .padding(.leading, 4)
                    .padding(.bottom, 8)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                        if i > 0 {
                            FDivider(height: 1, indent: 58, color: divColor)
                        }
                        row
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .profileCard()
        }
    }
}

private struct ProfileIconChip: View {
    let icon: IconData
    let color: Color
    let isDark: Bool

    var body: some View {
        Icon(icon, size: 17, color: AppGlass.of(isDark ? .dark : .light).accentInk(color))
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: 9).fill(color.withValues(alpha: isDark ? 0.2 : 0.12)))
    }
}

private struct ProfileRow<Trailing: View>: View {
    let icon: IconData
    let color: Color
    let label: String
    let isDark: Bool
    var onTap: (() -> Void)? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        let row = HStack(spacing: 0) {
            ProfileIconChip(icon: icon, color: color, isDark: isDark)
            Spacer().frame(width: 12)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Color.white.withValues(alpha: 0.9) : AppColors.textPrimary))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(width: 10)
            trailing
        }
        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
        .contentShape(Rectangle())

        if let onTap {
            row.pressable(action: onTap)
        } else {
            row
        }
    }
}

private struct ProfileValueRow: View {
    let icon: IconData
    let label: String
    let value: String
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            ProfileIconChip(icon: icon, color: AppColors.primary, isDark: isDark)
            Spacer().frame(width: 12)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Color.white.withValues(alpha: 0.9) : AppColors.textPrimary))
                .fixedSize()
            Spacer().frame(width: 12)
            Text(value)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                .lineLimit(1)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 12))
    }
}

private struct ProfileThemeRow: View {
    @Environment(ThemeViewModel.self) private var themeProvider
    let isDark: Bool
    @State private var busy = false

    private func setMode(_ mode: AppThemeMode) async {
        if busy || themeProvider.mode == mode { return }
        busy = true
        HapticFeedback.selectionClick()
        await SwitchLoadingOverlay.show(action: {
            try? await Task.sleep(for: .milliseconds(320))
            themeProvider.setMode(mode)
        })
        busy = false
    }

    var body: some View {
        let current = themeProvider.mode
        let options: [(mode: AppThemeMode, icon: IconData, label: String)] = [
            (.system, Icons.brightness_auto_rounded, L10n.settingsThemeSystem),
            (.light, Icons.light_mode_rounded, L10n.settingsThemeLight),
            (.dark, Icons.dark_mode_rounded, L10n.settingsThemeDark),
        ]

        ProfileRow(icon: Icons.palette_rounded, color: AppColors.primary, label: L10n.settingsAppearance, isDark: isDark) {
            HStack(spacing: 0) {
                ForEach(options, id: \.mode) { option in
                    let selected = current == option.mode
                    MaterialTooltip(message: option.label) {
                        Icon(option.icon, size: 16, color: selected ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2)
                            .padding(EdgeInsets.symmetric(horizontal: 14, vertical: 8))
                            .background(RoundedRectangle(cornerRadius: 7).fill(selected ? AppColors.primary : Color.clear))
                            .animation(.flutterEaseOut(0.2), value: selected)
                            .contentShape(Rectangle())
                            .pressable(enabled: !busy) { Task { await setMode(option.mode) } }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(option.label))
                    .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(2 + 1)
            // Tema terang: grey100 di atas kartu kaca nyaris tak terlihat → isi track + garis tepi.
            .background(RoundedRectangle(cornerRadius: 9).fill(isDark ? Color.white.withValues(alpha: 0.06) : AppGlass.of(.light).track))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(isDark ? Color.clear : AppGlass.of(.light).sep, lineWidth: 1))
        }
    }
}

private struct ProfileLanguageRow: View {
    @Environment(LocaleViewModel.self) private var localeProvider
    let isDark: Bool
    @State private var busy = false

    private func switchLocale(_ code: String) async {
        if busy { return }
        let current = localeProvider.locale ?? L10n.languageCode
        if current == code { return }
        busy = true
        HapticFeedback.selectionClick()
        await SwitchLoadingOverlay.show(action: {
            try? await Task.sleep(for: .milliseconds(200))
            localeProvider.setLocale(code)
        })
        busy = false
    }

    var body: some View {
        let current = localeProvider.locale ?? L10n.languageCode
        let options: [(code: String, label: String)] = [("id", "ID"), ("en", "EN")]

        ProfileRow(icon: Icons.language_rounded, color: Color(hex: 0xFF0288D1), label: L10n.settingsLanguage, isDark: isDark) {
            HStack(spacing: 0) {
                ForEach(options, id: \.code) { option in
                    let selected = current == option.code
                    Text(option.label)
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w700, color: selected ? Colors.white : AppGlass.of(isDark ? .dark : .light).ink2))
                        .padding(EdgeInsets.symmetric(horizontal: 16, vertical: 8))
                        .background(RoundedRectangle(cornerRadius: 7).fill(selected ? AppColors.primary : Color.clear))
                        .animation(.flutterEaseOut(0.2), value: selected)
                        .contentShape(Rectangle())
                        .pressable(enabled: !busy) { Task { await switchLocale(option.code) } }
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(2 + 1)
            // Tema terang: grey100 di atas kartu kaca nyaris tak terlihat → isi track + garis tepi.
            .background(RoundedRectangle(cornerRadius: 9).fill(isDark ? Color.white.withValues(alpha: 0.06) : AppGlass.of(.light).track))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(isDark ? Color.clear : AppGlass.of(.light).sep, lineWidth: 1))
        }
    }
}

private struct ProfileChevron: View {
    let isDark: Bool

    var body: some View {
        Icon(Icons.chevron_right_rounded, size: 20, color: isDark ? Color.white.withValues(alpha: 0.3) : AppGlass.of(isDark ? .dark : .light).ink2)
    }
}

private struct ProfileLogoutRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AuthViewModel.self) private var auth
    @Environment(EntityViewModel.self) private var entity
    @Environment(PermissionViewModel.self) private var permissions

    var body: some View {
        Text(L10n.logout)
            .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: AppGlass.of(colorScheme).textInk(AppColors.error)))
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .contentShape(Rectangle())
            .pressable(action: confirmLogout)
            .accessibilityAddTraits(.isButton)
    }

    private func confirmLogout() {
        let auth = auth
        let entity = entity
        let permissions = permissions
        Task {
            await Presenter.showDialog {
                CustomAlertDialog(
                    title: L10n.logout,
                    message: L10n.profileLogoutNote,
                    confirmLabel: L10n.logout,
                    cancelLabel: L10n.cancel,
                    confirmColor: AppColors.error,
                    onConfirm: {
                        Task {
                            permissions.clearPermissions()
                            await auth.logout()
                            entity.clearEntity()
                            AppRouter.shared.setRoot(.login)
                        }
                    }
                )
            }
        }
    }
}
