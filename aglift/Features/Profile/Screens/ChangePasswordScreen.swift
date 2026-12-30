import SwiftUI

struct ChangePasswordScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AuthViewModel.self) private var auth

    @State private var current = ""
    @State private var newPassword = ""
    @State private var confirm = ""
    @State private var currentError: String?
    @State private var newError: String?
    @State private var confirmError: String?
    @State private var autovalidate = false
    @State private var saving = false
    @State private var error: String?
    @State private var newFocusTrigger = 0
    @State private var confirmFocusTrigger = 0

    private func validateCurrent(_ value: String) -> String? {
        value.isEmpty ? L10n.changePasswordCurrentRequired : nil
    }

    private func validateNew(_ value: String) -> String? {
        if value.isEmpty { return L10n.changePasswordNewRequired }
        if value.utf16.count < 8 { return L10n.changePasswordMinLength }
        if value == current { return L10n.changePasswordSameAsCurrent }
        return nil
    }

    private func validateConfirm(_ value: String) -> String? {
        value != newPassword ? L10n.changePasswordMismatch : nil
    }

    @discardableResult
    private func revalidateAll() -> Bool {
        currentError = validateCurrent(current)
        newError = validateNew(newPassword)
        confirmError = validateConfirm(confirm)
        guard let first = currentError ?? newError ?? confirmError else { return true }
        Task {
            try? await Task.sleep(for: .seconds(1))
            AccessibilityNotification.Announcement(first).post()
        }
        return false
    }

    private func submit() async {
        if saving { return }
        autovalidate = true
        error = nil
        if !revalidateAll() { return }

        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        saving = true

        let mounted = AppRouter.shared.mountedCheck()
        let result = await auth.changePassword(current: current, new: newPassword, confirm: confirm)
        guard mounted() else { return }

        if result.ok {
            CustomSnackbar.show(message: L10n.changePasswordSuccess, type: .success)
            AppRouter.shared.pop()
            return
        }

        saving = false
        let message = result.statusCode == 404
            ? L10n.changePasswordUnavailable
            : (result.message ?? L10n.changePasswordFailed)
        error = message
        AccessibilityNotification.Announcement(message).post()
    }

    var body: some View {
        Scaffold(
            appBar: { CustomAppBar(title: L10n.changePassword) },
            body: {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L10n.changePasswordIntro)
                            .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2, height: 1.45))
                        Spacer().frame(height: 24)
                        AuthTextField(
                            label: L10n.changePasswordCurrent,
                            hint: L10n.changePasswordCurrentHint,
                            text: $current,
                            isPassword: true,
                            errorText: currentError,
                            prefixIcon: Icons.lock_outline_rounded,
                            textInputAction: .next,
                            textContentType: .password,
                            onSubmitted: { _ in newFocusTrigger += 1 }
                        )
                        Spacer().frame(height: 20)
                        AuthTextField(
                            label: L10n.changePasswordNew,
                            hint: L10n.changePasswordNewHint,
                            text: $newPassword,
                            isPassword: true,
                            errorText: newError,
                            prefixIcon: Icons.lock_reset_rounded,
                            textInputAction: .next,
                            textContentType: .newPassword,
                            focusTrigger: newFocusTrigger,
                            onSubmitted: { _ in confirmFocusTrigger += 1 }
                        )
                        Spacer().frame(height: 20)
                        AuthTextField(
                            label: L10n.changePasswordConfirm,
                            hint: L10n.changePasswordConfirmHint,
                            text: $confirm,
                            isPassword: true,
                            errorText: confirmError,
                            prefixIcon: Icons.lock_outline_rounded,
                            textInputAction: .done,
                            textContentType: .newPassword,
                            focusTrigger: confirmFocusTrigger,
                            onSubmitted: { _ in Task { await submit() } }
                        )
                        VStack(spacing: 0) {
                            if let error {
                                ChangePasswordErrorBanner(message: error)
                                    .padding(.top, 16)
                                    .transition(.identity)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .animation(.timingCurve(0, 0, 0.58, 1, duration: 0.2), value: error)
                        Spacer().frame(height: 28)
                        CustomButton(label: L10n.changePasswordSave, onPressed: { Task { await submit() } }, isLoading: saving)
                    }
                    .allowsHitTesting(!saving)
                    .padding(EdgeInsets.fromLTRB(20, 20, 20, 24))
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
            }
        )
        .onChange(of: current) { _, _ in
            if autovalidate { revalidateAll() }
            error = nil
        }
        .onChange(of: newPassword) { _, _ in
            if autovalidate { revalidateAll() }
            error = nil
        }
        .onChange(of: confirm) { _, _ in
            if autovalidate { revalidateAll() }
            error = nil
        }
    }
}

private struct ChangePasswordErrorBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String

    var body: some View {
        let isDark = colorScheme == .dark
        HStack(alignment: .center, spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 18, color: AppColors.error)
            Spacer().frame(width: 10)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w500, color: isDark ? Color(hex: 0xFFEF9A9A) : Color(hex: 0xFFC62828), height: 1.3))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .padding(1)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(isDark ? AppColors.error.withValues(alpha: 0.12) : Color(hex: 0xFFFDEDED)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.error.withValues(alpha: isDark ? 0.32 : 0.24), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
