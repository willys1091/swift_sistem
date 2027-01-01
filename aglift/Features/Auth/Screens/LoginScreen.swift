import SwiftUI

struct LoginScreen: View {
    static var introPending = false

    @Environment(AuthViewModel.self) private var auth
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(PermissionViewModel.self) private var permProvider
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private static let navy = Color(hex: 0xFF00386B)
    private static let steel = Color(hex: 0xFFB8D2EC)
    private static let introDuration = 1.1
    private static let discCurve = CubicCurve(a: 0.2, b: 0.85, c: 0.25, d: 1)
    private static let stepAnimation = Animation.linear(duration: 0.26)
    private static let stepTransition = AnyTransition.asymmetric(insertion: AnyTransition(LoginStepIncoming()), removal: AnyTransition(LoginStepOutgoing()))

    @State private var email = ""
    @State private var password = ""
    @State private var emailError: String?
    @State private var passwordError: String?
    @State private var autovalidate = false
    @State private var submitting = false
    @State private var showError = false
    @State private var errorMessage: String?
    @State private var passwordFocusTrigger = 0
    @State private var version: String?
    @State private var introStart: Date? = LoginScreen.introPending ? Date() : nil
    @State private var viewportHeight: CGFloat = 0
    @State private var challenge: TwoFactorChallenge?
    @FocusState private var emailFocused: Bool

    private func validateEmail(_ value: String) -> String? {
        let email = value.trimmed
        if email.isEmpty { return L10n.loginEmailRequired }
        if email.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@]+/) == nil { return L10n.loginEmailInvalid }
        return nil
    }

    private func validatePassword(_ value: String) -> String? {
        if value.isEmpty { return L10n.loginPasswordRequired }
        return nil
    }

    private func onFieldChanged() {
        if showError { showError = false }
    }

    private func login() async {
        if submitting { return }

        autovalidate = true
        emailError = validateEmail(email)
        passwordError = validatePassword(password)
        if let first = emailError ?? passwordError {
            Task {
                try? await Task.sleep(for: .seconds(1))
                AccessibilityNotification.Announcement(first).post()
            }
            return
        }

        emailFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        submitting = true
        showError = false

        let step = await auth.login(email.trimmed, password)

        switch step {
        case .failed:
            HapticFeedback.mediumImpact()
            submitting = false
            showError = true
            errorMessage = auth.errorMessage
            AccessibilityNotification.Announcement(auth.errorMessage ?? L10n.loginFailed).post()
        case .twoFactor:
            withAnimation(Self.stepAnimation) {
                submitting = false
                challenge = auth.challenge
            }
        case .signedIn:
            await continueSignedIn()
        }
    }

    private func cancelTwoFactor() {
        if challenge == nil { return }
        auth.clearChallenge()
        withAnimation(Self.stepAnimation) { challenge = nil }
    }

    private func continueSignedIn() async {
        let goToDashboard = await entityProvider.fetchAndAutoSelect()
        if goToDashboard, let entity = entityProvider.selectedEntity, let companyId = entity.companyId {
            await permProvider.fetchPermissions(userId: entity.id, companyId: companyId, force: true)
        }
        AppRouter.shared.setRoot(goToDashboard ? .dashboard : .entity)
    }

    private func revealTwoFactorMessage(_ proxy: ScrollViewProxy, animate: Bool) {
        if animate {
            withAnimation(.flutterEaseOut(0.2)) { proxy.scrollTo(TwoFactorPanel.messageAnchor) }
        } else {
            proxy.scrollTo(TwoFactorPanel.messageAnchor)
        }
    }

    private func introProgress(_ now: Date) -> Double {
        guard let introStart, !reduceMotion else { return 1 }
        return min(1, max(0, now.timeIntervalSince(introStart) / Self.introDuration))
    }

    private func rise(_ u: Double, _ row: Int) -> Double {
        let start = 0.4 + Double(row) * 0.055
        return MaterialCurves.easeOutCubic(min(1, max(0, (u - start) / 0.28)))
    }

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        let isLandscape = screenSize.width > screenSize.height
        let isTablet = screenSize.width >= 600
        let hero = LoginHeroLayout(screen: screenSize, top: screenPadding.top, isLandscape: isLandscape)
        let formSpacing: CGFloat = isLandscape ? 20 : 28
        let buttonSpacing: CGFloat = isLandscape ? 20 : 28
        let keyboardInset = viewportHeight > 0 ? max(0, screenSize.height - viewportHeight) : 0
        let bottomInset = max(0, screenPadding.bottom - keyboardInset)

        TimelineView(.animation(paused: introStart == nil)) { context in
            let u = introProgress(context.date)
            let m = Self.discCurve.transform(min(1, u / 0.6))
            let start = CGPoint(x: screenSize.width / 2, y: screenSize.height / 2)
            let center = CGPoint(x: start.x + (hero.discCenter.x - start.x) * m, y: start.y + (hero.discCenter.y - start.y) * m)
            let scale = 1 + (hero.scale - 1) * m
            let discR = 60 * scale
            let logo = 76 * scale
            let labelIn = MaterialCurves.easeOut(min(1, max(0, (u - 0.5) / 0.3)))
            let sheetIn = MaterialCurves.easeOutCubic(min(1, max(0, (u - 0.22) / 0.53)))
            let sheetShift = (1 - sheetIn) * (screenSize.height - hero.sheetTop + 40)
            let backdrop = 1 - MaterialCurves.easeInOut(min(1, max(0, (u - 0.1) / 0.55)))
            let day = glass.isDark ? 0 : 1 - backdrop

            ZStack(alignment: .topLeading) {
                if backdrop > 0 {
                    LoginBackdrop(glow: center, glowScale: scale)
                        .opacity(backdrop)
                        .ignoresSafeArea(.container)
                }
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            ZStack(alignment: .topLeading) {
                                LoginRing(center: center, scale: scale, day: day)
                                    .frame(width: screenSize.width, height: screenSize.height)
                                    .allowsHitTesting(false)
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: discR * 2, height: discR * 2)
                                    .shadowLayers(Circle(), [
                                        BoxShadow(color: Color.lerp(Color(.sRGB, red: 0, green: 8 / 255, blue: 20 / 255, opacity: 0.42), Color(.sRGB, red: 30 / 255, green: 50 / 255, blue: 110 / 255, opacity: 0.30), day), blurRadius: 28, offset: .offset(0, 10)),
                                        BoxShadow(color: Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.18), spreadRadius: 1),
                                    ])
                                    .position(center)
                                Image("logo")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: logo, height: logo)
                                    .position(center)
                                Text("AGLIFT")
                                    .style(TextStyle.googleFont(fontSize: AppFontSize.small * hero.scale / 0.8, fontWeight: .w700, color: Color.lerp(Self.steel, Self.navy, day), letterSpacing: 3.2))
                                    .padding(.leading, 3.2)
                                    .frame(width: screenSize.width)
                                    .opacity(labelIn)
                                    .offset(y: hero.labelTop + 6 * (1 - labelIn))
                            }
                            .frame(width: screenSize.width, height: hero.sheetTop, alignment: .topLeading)

                            GlassSurface(borderRadius: .vertical(top: 30), blur: 30) {
                                sheet(u: u, formSpacing: formSpacing, buttonSpacing: buttonSpacing, isLandscape: isLandscape, isTablet: isTablet, labelIn: labelIn, bottomInset: bottomInset, keyboardInset: keyboardInset, proxy: proxy)
                                    .frame(maxWidth: .infinity, minHeight: max(0, viewportHeight - hero.sheetTop), alignment: .top)
                            }
                            .offset(y: sheetShift)
                        }
                    }
                    .scrollBounceBehavior(.always)
                    .scrollDismissesKeyboard(.never)
                    .scrollIndicators(.hidden)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
                    .ignoresSafeArea(.container)
                }
            }
            .statusBarStyle(day > 0.5 ? .darkContent : .lightContent)
        }
        .onChange(of: email) { _, newValue in
            if autovalidate { emailError = validateEmail(newValue) }
            onFieldChanged()
        }
        .onChange(of: password) { _, newValue in
            if autovalidate { passwordError = validatePassword(newValue) }
            onFieldChanged()
        }
        .onAppear { LoginScreen.introPending = false }
        #if DEBUG
        .onAppear {
            if let raw = DebugLaunch.consume("AGLIFT_LOGIN_FORM") {
                let parts = raw.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
                let delay = ProcessInfo.processInfo.environment["AGLIFT_LOGIN_DELAY"].flatMap(Double.init) ?? 2.0
                DebugLaunch.after(delay) {
                    email = parts[0]
                    password = parts.count > 1 ? parts[1] : ""
                    Task { await login() }
                }
            }
        }
        #endif
        .task {
            version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            if introStart != nil {
                try? await Task.sleep(for: .seconds(Self.introDuration + 0.05))
                introStart = nil
            }
        }
    }

    @ViewBuilder
    private func sheet(u: Double, formSpacing: CGFloat, buttonSpacing: CGFloat, isLandscape: Bool, isTablet: Bool, labelIn: Double, bottomInset: CGFloat, keyboardInset: CGFloat, proxy: ScrollViewProxy) -> some View {
        let glass = AppGlass.of(colorScheme)
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .top) {
                if let challenge {
                    TwoFactorPanel(
                        challenge: challenge,
                        email: email.trimmed,
                        keyboardInset: keyboardInset,
                        onVerified: { await continueSignedIn() },
                        onCancel: cancelTwoFactor,
                        onRevealMessage: { animate in revealTwoFactorMessage(proxy, animate: animate) }
                    )
                    .id(challenge.token)
                    .transition(Self.stepTransition)
                } else {
                    loginForm(u: u, formSpacing: formSpacing, buttonSpacing: buttonSpacing)
                        .transition(Self.stepTransition)
                }
            }
            Spacer(minLength: 0)
            Text(version.map { L10n.loginVersion($0) } ?? "")
                .style(TextStyle.googleFont(fontSize: AppFontSize.caption, color: glass.ink2, letterSpacing: 0.2))
                .frame(maxWidth: .infinity)
                .opacity(labelIn)
                .padding(.top, 24)
                .padding(.bottom, 12 + bottomInset)
        }
        .padding(EdgeInsets(top: isLandscape ? 20 : 28, leading: 24, bottom: 0, trailing: 24))
        .frame(maxWidth: isTablet ? 480 : .infinity)
        .frame(maxWidth: .infinity)
    }

    private func loginForm(u: Double, formSpacing: CGFloat, buttonSpacing: CGFloat) -> some View {
        let glass = AppGlass.of(colorScheme)
        return VStack(alignment: .leading, spacing: 0) {
            Text(L10n.welcome)
                .style(TextStyle.googleFont(fontSize: AppFontSize.hero, fontWeight: .w700, color: glass.isDark ? glass.ink : Self.navy, letterSpacing: -0.52))
                .opacity(rise(u, 0))
                .offset(y: 12 * (1 - rise(u, 0)))
            Spacer().frame(height: 6)
            Text(L10n.loginSubtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2, height: 1.4))
                .opacity(rise(u, 1))
                .offset(y: 12 * (1 - rise(u, 1)))
            Spacer().frame(height: formSpacing)
            AuthTextField(
                label: L10n.email,
                hint: L10n.emailHint,
                text: $email,
                keyboardType: .emailAddress,
                errorText: emailError,
                prefixIcon: Icons.email_outlined,
                focus: $emailFocused,
                textInputAction: .next,
                textContentType: .username,
                onSubmitted: { _ in passwordFocusTrigger += 1 }
            )
            .opacity(rise(u, 2))
            .offset(y: 12 * (1 - rise(u, 2)))
            Spacer().frame(height: 20)
            AuthTextField(
                label: L10n.password,
                hint: L10n.loginPasswordHint,
                text: $password,
                isPassword: true,
                errorText: passwordError,
                prefixIcon: Icons.lock_outline_rounded,
                textInputAction: .done,
                textContentType: .password,
                focusTrigger: passwordFocusTrigger,
                onSubmitted: { _ in Task { await login() } }
            )
            .opacity(rise(u, 3))
            .offset(y: 12 * (1 - rise(u, 3)))
            VStack(spacing: 0) {
                if showError {
                    AuthErrorBanner(message: errorMessage ?? L10n.loginFailed)
                        .padding(.top, 16)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity)
            .clipped()
            .animation(.timingCurve(0, 0, 0.58, 1, duration: 0.2), value: showError)
            Spacer().frame(height: buttonSpacing)
            AuthPrimaryButton(label: L10n.login, isLoading: submitting) { Task { await login() } }
                .opacity(rise(u, 4))
                .offset(y: 12 * (1 - rise(u, 4)))
            Spacer().frame(height: 16)
            (Text(L10n.loginForgotPassword + " ")
                .font(AppFont.inter(AppFontSize.body))
                .tracking(0.25)
                .foregroundColor(glass.ink2)
             + Text(L10n.loginContactAdmin)
                .font(AppFont.inter(AppFontSize.body, .w600))
                .tracking(0.25)
                .foregroundColor(glass.ink))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 18)
                .opacity(rise(u, 5))
                .offset(y: 12 * (1 - rise(u, 5)))
        }
        .allowsHitTesting(!submitting && u >= 1)
    }
}

private struct LoginStepPhase: ViewModifier, Animatable {
    var progress: Double
    let entering: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let shown = entering ? MaterialCurves.easeOutCubic(progress) : MaterialCurves.cubic(0.55, 0.055, 0.675, 0.19, progress)
        content
            .opacity(shown)
            .modifier(LoginStepSlide(fraction: 0.04 * (1 - shown)))
    }
}

private struct LoginStepSlide: GeometryEffect {
    var fraction: Double

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 0, y: size.height * fraction))
    }
}

private struct LoginStepIncoming: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(LoginStepPhase(progress: phase == .willAppear ? 0 : 1, entering: true))
    }
}

private struct LoginStepOutgoing: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(LoginStepPhase(progress: phase == .didDisappear ? 0 : 1, entering: false))
    }
}

private struct LoginHeroLayout {
    let sheetTop: CGFloat
    let discCenter: CGPoint
    let scale: CGFloat
    let labelTop: CGFloat

    init(screen: CGSize, top: CGFloat, isLandscape: Bool) {
        let heroHeight = min(max(screen.height * 0.34, isLandscape ? 150 : 210), 300)
        sheetTop = heroHeight - 28
        let available = sheetTop - top
        scale = min(max(available / 205, 0.45), 0.8)
        let ring = 71.5 * scale
        let content = ring * 2 + 14 * scale + 15 * scale / 0.8
        let contentTop = top + (available - content) / 2
        let centerY = contentTop + ring
        discCenter = CGPoint(x: screen.width / 2, y: centerY)
        labelTop = centerY + ring + 14 * scale
    }
}

private struct LoginBackdrop: View {
    static let base = Color(hex: 0xFF00284F)

    let glow: CGPoint
    let glowScale: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let rect = Path(CGRect(origin: .zero, size: size))
            ctx.fill(rect, with: .color(Self.base))
            ctx.fill(rect, with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color(.sRGB, red: 0, green: 58 / 255, blue: 110 / 255, opacity: 0.95), location: 0),
                    .init(color: Color(.sRGB, red: 0, green: 40 / 255, blue: 79 / 255, opacity: 0), location: 0.46),
                    .init(color: Color(.sRGB, red: 0, green: 15 / 255, blue: 33 / 255, opacity: 0.9), location: 1),
                ]),
                startPoint: CGPoint(x: size.width / 2, y: 0),
                endPoint: CGPoint(x: size.width / 2, y: size.height)
            ))
            ctx.fill(rect, with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.30), location: 0),
                    .init(color: Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.10), location: 122.0 / 216.0),
                    .init(color: Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0), location: 1),
                ]),
                center: glow,
                startRadius: 0,
                endRadius: 216 * glowScale
            ))
        }
    }
}

private struct LoginRing: View {
    let center: CGPoint
    let scale: CGFloat
    let day: Double

    private static let arcLit: [Color] = [
        0xFF4A7099, 0xFF577BA1, 0xFF6386AA, 0xFF7090B2, 0xFF7D9BBB, 0xFF8AA6C3,
        0xFF96B1CC, 0xFFA3BCD4, 0xFFB0C7DD, 0xFFBDD1E5, 0xFFC9DCEE, 0xFFD6E7F6,
    ].map { Color(hex: $0) }
    private static let arcInk = Color(hex: 0xFF00284F)

    var body: some View {
        Canvas { ctx, _ in
            var ring = ctx
            ring.translateBy(x: center.x, y: center.y)
            ring.scaleBy(x: scale, y: scale)
            for k in 0..<12 {
                var arc = Path()
                arc.addArc(center: .zero, radius: 71.5, startAngle: .degrees(-87 + Double(k) * 30), endAngle: .degrees(-87 + Double(k) * 30 + 24), clockwise: false)
                ring.stroke(arc, with: .color(Color.lerp(Self.arcLit[k], Self.arcInk, 0.35 * day)), style: StrokeStyle(lineWidth: 6, lineCap: .butt))
            }
        }
    }
}
