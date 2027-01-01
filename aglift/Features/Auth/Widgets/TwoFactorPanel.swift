import SwiftUI
import UIKit

struct TwoFactorPanel: View {
    static let messageAnchor = "twoFactorMessage"

    private static let navy = Color(hex: 0xFF00386B)
    private static let resendCooldown = Duration(seconds: 30)

    let email: String
    let keyboardInset: CGFloat
    let onVerified: () async -> Void
    let onCancel: () -> Void
    let onRevealMessage: (Bool) -> Void

    @Environment(AuthViewModel.self) private var auth
    @Environment(\.colorScheme) private var colorScheme

    @State private var challenge: TwoFactorChallenge
    @State private var method: TwoFactorMethod
    @State private var code = ""
    @State private var resendAvailableAt: DateTime?
    @State private var submitting = false
    @State private var sending = false
    @State private var expired = false
    @State private var error: String?
    @State private var info: String?
    @State private var codeInvalid = false
    @State private var ticks = 0
    @State private var started = false
    @State private var mounted = true
    @State private var otp = TwoFactorOtpController()
    @State private var otpFocused = false
    @FocusState private var recoveryFocused: Bool

    init(
        challenge: TwoFactorChallenge,
        email: String,
        keyboardInset: CGFloat,
        onVerified: @escaping () async -> Void,
        onCancel: @escaping () -> Void,
        onRevealMessage: @escaping (Bool) -> Void
    ) {
        self.email = email
        self.keyboardInset = keyboardInset
        self.onVerified = onVerified
        self.onCancel = onCancel
        self.onRevealMessage = onRevealMessage
        _challenge = State(initialValue: challenge)
        _method = State(initialValue: challenge.primaryMethod)
        _resendAvailableAt = State(initialValue: challenge.emailSent ? DateTime.now().add(Self.resendCooldown) : nil)
    }

    private var resendWait: Duration? {
        guard let at = resendAvailableAt else { return nil }
        let left = at.difference(DateTime.now())
        return left.isNegative ? nil : left
    }

    private var description: String {
        switch method {
        case .totp: return L10n.twoFactorTotpDesc
        case .email: return challenge.emailSent ? L10n.twoFactorEmailDesc(email) : L10n.twoFactorEmailSending(email)
        case .recoveryCode: return L10n.twoFactorRecoveryDesc
        }
    }

    private func start() {
        if started { return }
        started = true
        otp.acceptsFocus = method.isNumericCode
        DispatchQueue.main.async {
            if !mounted { return }
            if method == .email && !challenge.emailSent {
                Task { await sendEmailCode() }
            } else {
                focusCode()
            }
        }
    }

    private func runTicker() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            tick()
        }
    }

    private func tick() {
        if expired { return }
        let now = DateTime.now()
        if !submitting && !sending && challenge.isExpiredAt(now) {
            unfocusCode()
            expired = true
            error = nil
            info = nil
            return
        }
        if method == .email, let at = resendAvailableAt {
            if !now.isBefore(at) { resendAvailableAt = nil }
            ticks += 1
        }
    }

    private func focusCode() {
        if method.isNumericCode {
            otp.focus()
        } else {
            recoveryFocused = true
        }
    }

    private func unfocusCode() {
        recoveryFocused = false
        otp.unfocus()
    }

    private func focusCodeNextFrame() {
        DispatchQueue.main.async {
            if mounted && !expired { focusCode() }
        }
    }

    private func revealMessage(animate: Bool = true) {
        if error == nil && info == nil { return }
        onRevealMessage(animate)
    }

    private func submit() async {
        if submitting || sending || expired { return }
        let value = method.isNumericCode ? code : code.trimmed
        let complete = method.isNumericCode ? value.count == TwoFactorMethod.numericCodeLength : !value.isEmpty
        if !complete {
            error = L10n.twoFactorCodeRequired
            codeInvalid = true
            info = nil
            focusCode()
            return
        }

        submitting = true
        error = nil
        info = nil
        let result = await auth.verifyTwoFactor(challenge: challenge, method: method, code: value)
        if !mounted { return }

        if result.ok {
            unfocusCode()
            await onVerified()
            submitting = false
            return
        }

        HapticFeedback.mediumImpact()
        if result.error == .expired {
            unfocusCode()
            submitting = false
            expired = true
            return
        }
        submitting = false
        error = messageFor(result)
        codeInvalid = result.error == .wrongCode
        if result.error == .wrongCode {
            code = ""
            if method == .email { resendAvailableAt = nil }
        }
        focusCode()
    }

    private func sendEmailCode() async {
        if sending || expired { return }
        sending = true
        error = nil
        info = nil
        let result = await auth.resendTwoFactorCode(challenge)
        if !mounted { return }

        if result.ok {
            sending = false
            challenge = challenge.afterResend(result.expiresIn)
            resendAvailableAt = DateTime.now().add(Self.resendCooldown)
            info = L10n.twoFactorCodeSent
            code = ""
            focusCodeNextFrame()
            return
        }

        HapticFeedback.mediumImpact()
        sending = false
        if result.error == .expired {
            unfocusCode()
            expired = true
        } else {
            error = messageFor(result)
            codeInvalid = false
            if result.error == .tooManyAttempts {
                resendAvailableAt = DateTime.now().add(Self.resendCooldown)
            }
        }
    }

    private func switchMethod(_ next: TwoFactorMethod) {
        if submitting || sending { return }
        method = next
        otp.acceptsFocus = next.isNumericCode
        code = ""
        error = nil
        info = nil
        if next.isNumericCode {
            focusCode()
        } else {
            focusCodeNextFrame()
        }
        if next == .email && !challenge.emailSent {
            Task { await sendEmailCode() }
        }
    }

    private func messageFor(_ result: TwoFactorResult) -> String {
        switch result.error {
        case .wrongCode:
            switch method {
            case .totp: return L10n.twoFactorWrongCode
            case .email: return L10n.twoFactorWrongEmailCode
            case .recoveryCode: return L10n.twoFactorWrongRecoveryCode
            }
        case .methodUnavailable: return L10n.twoFactorMethodUnavailable
        case .expired: return L10n.twoFactorExpired
        case .tooManyAttempts: return L10n.twoFactorTooManyAttempts
        case .emailUnavailable: return L10n.twoFactorEmailUnavailable
        case .serverNotReady: return L10n.twoFactorServerNotReady
        case .network: return L10n.noInternetConnection
        case .unknown, nil: return result.serverMessage ?? L10n.twoFactorFailed
        }
    }

    private func switchLabel(_ method: TwoFactorMethod) -> String {
        switch method {
        case .totp: return L10n.twoFactorUseTotp
        case .email: return L10n.twoFactorUseEmail
        case .recoveryCode: return L10n.twoFactorUseRecoveryCode
        }
    }

    private static func mmss(_ d: Duration) -> String {
        let s = d.inSeconds + (d.inMilliseconds % 1000 > 0 ? 1 : 0)
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        VStack(alignment: .leading, spacing: 0) {
            Text(L10n.twoFactorTitle)
                .style(TextStyle.googleFont(fontSize: AppFontSize.display, fontWeight: .w700, color: glass.isDark ? glass.ink : Self.navy, letterSpacing: -0.44))
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 6)
            Text(expired ? L10n.twoFactorExpired : description)
                .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2, height: 1.4))
                .frame(maxWidth: .infinity, alignment: .leading)
            if expired {
                Spacer().frame(height: 28)
                AuthPrimaryButton(label: L10n.twoFactorBackToLogin, isLoading: false, onPressed: onCancel)
            } else {
                form(glass)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { start() }
        .onDisappear { mounted = false }
        .task { await runTicker() }
        .onChange(of: keyboardInset) { old, new in
            if new > old && (error != nil || info != nil) {
                DispatchQueue.main.async {
                    if mounted { revealMessage(animate: false) }
                }
            }
        }
        .onChange(of: expired) { _, isExpired in
            if isExpired { AccessibilityNotification.Announcement(L10n.twoFactorExpired).post() }
        }
        .onChange(of: error) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
        .onChange(of: info) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
    }

    @ViewBuilder
    private func form(_ glass: AppGlass) -> some View {
        let disabledInk = MaterialScheme.of(colorScheme).onSurface.withValues(alpha: 0.38)
        let otherMethods = challenge.methods.filter { $0 != method }
        Spacer().frame(height: 24)
        codeField
            .allowsHitTesting(!(submitting || sending))
        if method == .email {
            resendRow(glass)
        }
        VStack(spacing: 0) {
            MessageSlot(message: error ?? info, isError: error != nil, onShown: { revealMessage() })
            Spacer().frame(height: 24)
        }
        .id(Self.messageAnchor)
        AuthPrimaryButton(label: L10n.twoFactorVerify, isLoading: submitting) {
            Task { await submit() }
        }
        Spacer().frame(height: 8)
        ForEach(otherMethods, id: \.self) { other in
            TextButtonView(disabledForegroundColor: disabledInk, onPressed: submitting || sending ? nil : { switchMethod(other) }) {
                Text(switchLabel(other)).style(nil)
            }
            .frame(maxWidth: .infinity)
        }
        TextButtonView(foregroundColor: glass.ink2, disabledForegroundColor: disabledInk, onPressed: submitting ? nil : onCancel) {
            Text(L10n.twoFactorBackToLogin).style(nil)
        }
        .frame(maxWidth: .infinity)
    }

    private var recoveryCode: Binding<String> {
        Binding(
            get: { code },
            set: { value in
                if value == code { return }
                code = value
                if error != nil { error = nil }
            }
        )
    }

    private var codeField: some View {
        VStack(spacing: 0) {
            if method.isNumericCode {
                OtpBoxes(text: code, focused: otpFocused, hasError: error != nil && codeInvalid)
                    .contentShape(Rectangle())
                    .onTapGesture { otp.focus() }
                    .onLongPressGesture(minimumDuration: 0.5) { otp.showPasteMenu() }
                    .accessibilityHidden(true)
            } else {
                AuthTextField(
                    label: L10n.twoFactorRecoveryLabel,
                    hint: L10n.twoFactorRecoveryHint,
                    text: recoveryCode,
                    prefixIcon: Icons.key_rounded,
                    focus: $recoveryFocused,
                    textInputAction: .done,
                    onSubmitted: { _ in Task { await submit() } },
                    autocorrect: false
                )
            }
        }
        .background {
            OtpInputSink(
                text: method.isNumericCode ? $code : .constant(""),
                controller: otp,
                label: L10n.twoFactorCodeLabel,
                onFocusChange: { otpFocused = $0 },
                onChanged: { _ in
                    if error != nil || info != nil {
                        error = nil
                        info = nil
                    }
                },
                onCompleted: { _ in Task { await submit() } }
            )
            .allowsHitTesting(false)
            .accessibilityHidden(!method.isNumericCode)
        }
    }

    @ViewBuilder
    private func resendRow(_ glass: AppGlass) -> some View {
        let _ = ticks
        let wait = resendWait
        HStack(alignment: .center, spacing: 0) {
            if wait == nil {
                Text(L10n.twoFactorNoCode)
                    .style(TextStyle.googleFont(fontSize: AppFontSize.body, color: glass.ink2))
            }
            TextButtonView(
                disabledForegroundColor: glass.ink2,
                padding: EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8),
                onPressed: sending || submitting || wait != nil ? nil : { Task { await sendEmailCode() } }
            ) {
                if sending {
                    CircularProgressIndicator(strokeWidth: 2, size: 16)
                } else {
                    Text(wait.map { L10n.twoFactorResendIn(Self.mmss($0)) } ?? L10n.twoFactorResend)
                        .style(nil)
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                }
            }
            .layoutPriority(wait == nil ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }
}

final class TwoFactorOtpController {
    fileprivate weak var field: OtpTextField?
    fileprivate var acceptsFocus = true
    private var pendingFocus = false

    func focus() {
        pendingFocus = true
        applyFocus()
    }

    func unfocus() {
        pendingFocus = false
        field?.resignFirstResponder()
    }

    func showPasteMenu() {
        field?.presentPasteMenu()
    }

    fileprivate func applyFocus() {
        guard pendingFocus, let field, field.window != nil else { return }
        if field.isFirstResponder || field.becomeFirstResponder() { pendingFocus = false }
    }
}

enum TwoFactorCodeInput {
    nonisolated static func digits(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { $0 >= "0" && $0 <= "9" }))
    }

    nonisolated static func apply(old: String, range: NSRange, replacement: String, length: Int) -> String {
        let incoming = digits(replacement)
        if incoming.count >= length { return String(incoming.prefix(length)) }
        let source = old as NSString
        guard range.location >= 0, range.length >= 0, range.location <= source.length, range.length <= source.length - range.location else { return old }
        let merged = digits(source.replacingCharacters(in: range, with: replacement))
        if merged.count <= length { return merged }
        if old.count == length && range.length == 0 { return old }
        return String(merged.prefix(length))
    }

    nonisolated static func incoming(old: String, text: String) -> String {
        let before = Array(old.utf16)
        let after = text.utf16.filter { $0 != 0x0A }
        if after.starts(with: before) { return String(decoding: after[before.count...], as: UTF16.self) }
        var start = 0
        while start < before.count && start < after.count && before[start] == after[start] { start += 1 }
        var beforeEnd = before.count
        var afterEnd = after.count
        while beforeEnd > start && afterEnd > start && before[beforeEnd - 1] == after[afterEnd - 1] {
            beforeEnd -= 1
            afterEnd -= 1
        }
        return String(decoding: after[start..<afterEnd], as: UTF16.self)
    }

    nonisolated static func settle(old: String, text: String, length: Int) -> String {
        let code = digits(incoming(old: old, text: text))
        if code.count >= length { return String(code.prefix(length)) }
        let merged = digits(text)
        if merged.count <= length { return merged }
        if old.count == length { return old }
        return String(merged.prefix(length))
    }
}

private struct OtpBoxes: View {
    private static let length = TwoFactorMethod.numericCodeLength

    let text: String
    let focused: Bool
    let hasError: Bool

    var body: some View {
        let digits = Array(text)
        HStack(spacing: 8) {
            ForEach(0..<Self.length, id: \.self) { i in
                OtpBox(
                    digit: i < digits.count ? String(digits[i]) : "",
                    active: focused && (i == digits.count || (i == Self.length - 1 && digits.count == Self.length)),
                    hasError: hasError
                )
            }
        }
        .frame(height: 56)
    }
}

private struct OtpBox: View {
    @Environment(\.colorScheme) private var colorScheme
    let digit: String
    let active: Bool
    let hasError: Bool

    private static let fill = Color(hex: 0xFFF2F2F7)
    private static let border = Color(hex: 0xFFE3E3EC)
    private static let navy = Color(hex: 0xFF00386B)
    private static let radius: CGFloat = 12
    private static let ringWidth: CGFloat = 3

    var body: some View {
        let isDark = colorScheme == .dark
        let focusColor = isDark ? AppColors.primaryLight : AppColors.primary
        let idleBorder = isDark ? Color.white.withValues(alpha: 0.10) : Self.border
        let idleFill = isDark ? Color.white.withValues(alpha: 0.06) : Self.fill
        let activeFill = isDark ? AppColors.darkSurface : AppColors.white
        let borderColor = hasError ? AppColors.error : (active ? focusColor : idleBorder)
        let spread: CGFloat = active ? Self.ringWidth : 0
        Text(digit)
            .style(TextStyle.googleFont(fontSize: AppFontSize.display, fontWeight: .w600, color: isDark ? Colors.white : Self.navy))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: Self.radius)
                        .fill(focusColor.withValues(alpha: 0.16))
                        .padding(-spread)
                        .opacity(active ? 1 : 0)
                    RoundedRectangle(cornerRadius: Self.radius)
                        .fill(active ? activeFill : idleFill)
                    RoundedRectangle(cornerRadius: Self.radius)
                        .strokeBorder(borderColor, lineWidth: active || hasError ? 1.5 : 1)
                }
                .animation(.flutterEaseOut(0.15), value: active)
                .animation(.flutterEaseOut(0.15), value: hasError)
            }
    }
}

private struct OtpInputSink: UIViewRepresentable {
    @Binding var text: String
    let controller: TwoFactorOtpController
    let label: String
    let onFocusChange: (Bool) -> Void
    let onChanged: (String) -> Void
    let onCompleted: (String) -> Void

    func makeUIView(context: Context) -> OtpTextField {
        let field = OtpTextField()
        field.delegate = context.coordinator
        field.keyboardType = .numberPad
        field.textContentType = .oneTimeCode
        field.returnKeyType = .done
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.borderStyle = .none
        field.backgroundColor = .clear
        field.textColor = .clear
        field.tintColor = .clear
        field.addTarget(context.coordinator, action: #selector(Coordinator.edited(_:)), for: .editingChanged)
        field.addInteraction(context.coordinator.menu)
        field.pasteMenu = context.coordinator.menu
        field.controller = controller
        controller.field = field
        return field
    }

    func updateUIView(_ field: OtpTextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text {
            field.text = text
            field.caretToEnd()
        }
        field.accessibilityLabel = label
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: OtpTextField, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    static func dismantleUIView(_ field: OtpTextField, coordinator: Coordinator) {
        field.resignFirstResponder()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate, UIEditMenuInteractionDelegate {
        var parent: OtpInputSink
        lazy var menu = UIEditMenuInteraction(delegate: self)

        init(parent: OtpInputSink) {
            self.parent = parent
        }

        private func commit(_ field: UITextField, _ value: String) {
            field.text = value
            (field as? OtpTextField)?.caretToEnd()
            if parent.text != value { parent.text = value }
            parent.onChanged(value)
            if value.count == TwoFactorMethod.numericCodeLength { parent.onCompleted(value) }
        }

        func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            let old = textField.text ?? ""
            let next = TwoFactorCodeInput.apply(old: old, range: range, replacement: string, length: TwoFactorMethod.numericCodeLength)
            if next != old { commit(textField, next) }
            return false
        }

        @objc func edited(_ field: UITextField) {
            let value = TwoFactorCodeInput.settle(old: parent.text, text: field.text ?? "", length: TwoFactorMethod.numericCodeLength)
            if value != parent.text {
                commit(field, value)
            } else if field.text != value {
                field.text = value
                (field as? OtpTextField)?.caretToEnd()
            }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            (textField as? OtpTextField)?.caretToEnd()
            parent.onFocusChange(true)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.onFocusChange(false)
        }

        func textFieldDidChangeSelection(_ textField: UITextField) {
            (textField as? OtpTextField)?.caretToEnd()
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            let value = textField.text ?? ""
            textField.resignFirstResponder()
            parent.onCompleted(value)
            return false
        }

        func editMenuInteraction(_ interaction: UIEditMenuInteraction, menuFor configuration: UIEditMenuConfiguration, suggestedActions: [UIMenuElement]) -> UIMenu? {
            UIMenu(children: Self.pasteOnly(suggestedActions))
        }

        func editMenuInteraction(_ interaction: UIEditMenuInteraction, targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
            interaction.view?.bounds ?? .null
        }

        private static func pasteOnly(_ elements: [UIMenuElement]) -> [UIMenuElement] {
            elements.flatMap { element -> [UIMenuElement] in
                if let command = element as? UICommand {
                    return command.action == #selector(UIResponderStandardEditActions.paste(_:)) ? [command] : []
                }
                if let menu = element as? UIMenu { return pasteOnly(menu.children) }
                return []
            }
        }
    }
}

fileprivate final class OtpTextField: UITextField {
    weak var controller: TwoFactorOtpController?
    weak var pasteMenu: UIEditMenuInteraction?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in
            self?.controller?.applyFocus()
        }
    }

    override var canBecomeFirstResponder: Bool {
        (controller?.acceptsFocus ?? true) && super.canBecomeFirstResponder
    }

    override var canBecomeFocused: Bool {
        (controller?.acceptsFocus ?? true) && super.canBecomeFocused
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        action == #selector(UIResponderStandardEditActions.paste(_:)) && UIPasteboard.general.hasStrings
    }

    override func caretRect(for position: UITextPosition) -> CGRect {
        .zero
    }

    override func selectionRects(for range: UITextRange) -> [UITextSelectionRect] {
        []
    }

    func caretToEnd() {
        let end = endOfDocument
        if let current = selectedTextRange, compare(current.start, to: end) == .orderedSame, compare(current.end, to: end) == .orderedSame { return }
        selectedTextRange = textRange(from: end, to: end)
    }

    func presentPasteMenu() {
        guard window != nil, UIPasteboard.general.hasStrings else { return }
        if !isFirstResponder && !becomeFirstResponder() { return }
        pasteMenu?.presentEditMenu(with: UIEditMenuConfiguration(identifier: nil, sourcePoint: CGPoint(x: bounds.midX, y: bounds.minY)))
    }
}

private struct SizeFactorLayout: Layout {
    var factor: CGFloat

    var animatableData: CGFloat {
        get { factor }
        set { factor = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return CGSize(width: proposal.width ?? 0, height: 0) }
        let size = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: size.height * factor)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        child.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}

private struct MessageSlot: View {
    private struct Key: Equatable {
        let message: String?
        let isError: Bool
    }

    let message: String?
    let isError: Bool
    let onShown: () -> Void

    @State private var shown: String?
    @State private var shownIsError: Bool
    @State private var factor: CGFloat
    @State private var opened: Bool
    @State private var generation = 0

    init(message: String?, isError: Bool, onShown: @escaping () -> Void) {
        self.message = message
        self.isError = isError
        self.onShown = onShown
        _shown = State(initialValue: message)
        _shownIsError = State(initialValue: isError)
        _factor = State(initialValue: message == nil ? 0 : 1)
        _opened = State(initialValue: message != nil)
    }

    private func notifyShown() {
        let token = generation
        DispatchQueue.main.async {
            if token == generation && shown != nil { onShown() }
        }
    }

    private func open() {
        if factor == 1 { return }
        generation += 1
        let token = generation
        withAnimation(.flutterEaseOut(0.2)) {
            factor = 1
        } completion: {
            guard token == generation else { return }
            opened = true
            notifyShown()
        }
    }

    private func close() {
        opened = false
        generation += 1
        let token = generation
        withAnimation(.flutterEaseOut(0.2)) {
            factor = 0
        } completion: {
            guard token == generation else { return }
            shown = nil
        }
    }

    private func update(from old: Key) {
        guard let message else {
            if old.message != nil { close() }
            return
        }
        let changed = message != shown || isError != shownIsError
        shown = message
        shownIsError = isError
        if opened {
            if changed { notifyShown() }
        } else {
            open()
        }
    }

    var body: some View {
        SizeFactorLayout(factor: factor) {
            if let shown {
                Group {
                    if shownIsError {
                        AuthErrorBanner(message: shown)
                    } else {
                        InfoNote(message: shown)
                    }
                }
                .padding(.top, 16)
            }
        }
        .clipped()
        .onChange(of: Key(message: message, isError: isError)) { old, _ in
            update(from: old)
        }
    }
}

private struct InfoNote: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        HStack(alignment: .center, spacing: 0) {
            Icon(Icons.check_circle_outline_rounded, size: 18, color: glass.accentInk(AppColors.success))
            Spacer().frame(width: 8)
            Text(message)
                .style(TextStyle.googleFont(fontSize: AppFontSize.body, fontWeight: .w500, color: glass.isDark ? glass.accentInk(AppColors.success) : Color(hex: 0xFF2E7D32)))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
