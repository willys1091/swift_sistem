import SwiftUI
import UIKit

private let curveC1 = CubicCurve(a: 0.2, b: 0.6, c: 0.3, d: 1)
private let curveC2 = CubicCurve(a: 0.2, b: 0.7, c: 0.3, d: 1)
private let curveC3 = CubicCurve(a: 0.2, b: 0.7, c: 0.2, d: 1)
private let curveCX = CubicCurve(a: 0.6, b: 0, c: 0.3, d: 1)
private let curveEaseIn = CubicCurve(a: 0.42, b: 0, c: 1, d: 1)

private func seg(_ t: Double, _ a: Double, _ b: Double, _ curve: FlutterCurve? = nil) -> Double {
    let x = min(max((t - a) / (b - a), 0), 1)
    return curve?.transform(x) ?? x
}

private struct RGBA {
    let r: Double
    let g: Double
    let b: Double
    let a: Double

    init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init(hex: UInt32) {
        self.init(Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255, 1)
    }

    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(Double(r), Double(g), Double(b), Double(a))
    }

    func lerp(_ other: RGBA, _ t: Double) -> RGBA {
        RGBA(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t, a + (other.a - a) * t)
    }

    func color(alpha factor: Double = 1) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a * factor)
    }
}

private struct SplashTimeline {
    let reduceMotion: Bool
    let workDoneAt: Double?
    let toLogin: Bool

    var exitDuration: Double { toLogin ? 0.35 : 0.6 }

    private var firstArc: Double { reduceMotion ? 0.15 : 0.55 }
    private var arcStep: Double { reduceMotion ? 0.06 : 0.13 }
    var arcLit: Double { reduceMotion ? 0.05 : 0.07 }
    private var hold: Double { reduceMotion ? 0.1 : 0.15 }

    func arcStart(_ index: Int) -> Double? {
        if index < 10 { return firstArc + Double(index) * arcStep }
        guard let g = workDoneAt else { return nil }
        let eleventh = max(firstArc + 10 * arcStep, g)
        if index == 10 { return eleventh }
        return max(firstArc + 11 * arcStep, eleventh + arcStep)
    }

    var exitStart: Double? {
        guard let last = arcStart(11) else { return nil }
        return last + arcLit + hold
    }

    var navigateAt: Double? {
        guard let exit = exitStart else { return nil }
        return reduceMotion ? exit : exit + exitDuration
    }
}

private struct SplashFrame {
    var backdrop: Double
    var grid: Double
    var gridRadius: Double
    var ring: Double
    var ringScale: Double
    var arcs: [Double]
    var pulse: Double
    var title: Double
    var titleSpacing: Double
    var rule: Double
    var ruleScale: Double
    var label: Double
    var labelShift: Double
    var version: Double
    var mark: Double
    var markScale: Double
    var discScale: Double
    var discReveal: Double
    var shadow: Double

    static func at(_ t: Double, _ timeline: SplashTimeline, _ size: CGSize) -> SplashFrame {
        let arcs = (0..<12).map { index -> Double in
            guard let start = timeline.arcStart(index) else { return 0 }
            return seg(t, start, start + timeline.arcLit)
        }

        if timeline.reduceMotion {
            let fade = seg(t, 0, 0.2)
            return SplashFrame(
                backdrop: fade, grid: fade, gridRadius: 560, ring: fade, ringScale: 1, arcs: arcs, pulse: 1,
                title: fade, titleSpacing: 0.36, rule: fade, ruleScale: 1, label: fade, labelShift: 0, version: fade,
                mark: 1, markScale: 1, discScale: 1, discReveal: 0, shadow: 1
            )
        }

        let u = timeline.exitStart.map { (t - $0) / timeline.exitDuration } ?? 0
        let toLogin = timeline.toLogin
        let textOut = 1 - seg(u, 0, toLogin ? 0.6 : 0.28)
        let ringOut = toLogin ? 0 : seg(u, 0, 0.33, curveEaseIn)
        let gridOut = toLogin ? seg(u, 0, 1, curveEaseIn) : ringOut
        let markOut = toLogin ? 0 : seg(u, 0.08, 0.42, curveEaseIn)
        let reveal = toLogin ? 0 : seg(u, 0.25, 1, curveCX)
        let cover = ((size.width * size.width + size.height * size.height).squareRoot() / 2 + 8) / SplashScreen.discRadius

        let grid = seg(t, 0.1, 0.95, curveC1)
        let ring = seg(t, 0.2, 0.5, curveC2)
        let title = seg(t, 0.7, 1.15, curveC3)
        let rule = seg(t, 0.9, 1.25, curveC3)
        let label = seg(t, 0.95, 1.3, curveC3)
        let pulseFrom = timeline.arcStart(9)! + timeline.arcLit
        let pulse = timeline.workDoneAt == nil && t > pulseFrom
            ? 0.725 + 0.275 * cos(2 * Double.pi * (t - pulseFrom) / 1.2)
            : 1.0

        return SplashFrame(
            backdrop: seg(t, 0, 0.6),
            grid: grid * (1 - gridOut),
            gridRadius: 31 + (560 - 31) * grid,
            ring: ring * (1 - ringOut),
            ringScale: (0.94 + 0.06 * ring) * (1 + 0.07 * ringOut),
            arcs: arcs,
            pulse: pulse,
            title: title * textOut,
            titleSpacing: 0.62 - 0.26 * title,
            rule: rule * textOut,
            ruleScale: rule,
            label: label * textOut,
            labelShift: 5 * (1 - label),
            version: seg(t, 1.1, 1.5) * textOut,
            mark: 1 - markOut,
            markScale: 1 - 0.18 * markOut,
            discScale: 1 + (cover - 1) * reveal,
            discReveal: reveal,
            shadow: toLogin ? 1 : 1 - seg(u, 0.25, 0.45)
        )
    }
}

struct SplashScreen: View {
    @Environment(AppVersionViewModel.self) private var versionProvider
    @Environment(AuthViewModel.self) private var auth
    @Environment(EntityViewModel.self) private var entityProvider
    @Environment(PermissionViewModel.self) private var permProvider
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let discRadius: CGFloat = 60
    private static let background = Color(hex: 0xFF00284F)
    private static let logoSize: CGFloat = 76
    private static let titleSize: CGFloat = 22
    private static let labelSpacing: CGFloat = 2.64
    private static let arcIdle = RGBA(1, 1, 1, 0.13)
    private static let arcLit: [RGBA] = [
        0xFF4A7099, 0xFF577BA1, 0xFF6386AA, 0xFF7090B2, 0xFF7D9BBB, 0xFF8AA6C3,
        0xFF96B1CC, 0xFFA3BCD4, 0xFFB0C7DD, 0xFFBDD1E5, 0xFFC9DCEE, 0xFFD6E7F6,
    ].map { RGBA(hex: $0) }

    @State private var start = Date()
    @State private var appVersion = ""
    @State private var hideStatusBar = true
    @State private var reduceMotion: Bool?
    @State private var destination: AppRoot?
    @State private var workDoneAt: Double?

    private var timeline: SplashTimeline {
        SplashTimeline(reduceMotion: reduceMotion ?? accessibilityReduceMotion, workDoneAt: workDoneAt, toLogin: destination == .login || destination?.isUpdateRequired == true)
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            TimelineView(.animation) { context in
                let t = max(0, context.date.timeIntervalSince(start))
                let frame = SplashFrame.at(t, timeline, size)
                let target = destination == .login ? AppColors.background : AppGlass.of(colorScheme).page
                let titleSpacing = frame.titleSpacing * Self.titleSize
                let versionBaseline = size.height - screenPadding.bottom - 12

                ZStack(alignment: .topLeading) {
                    Self.background
                    Canvas { ctx, canvasSize in
                        paintBackdrop(&ctx, canvasSize, center, frame)
                        paintGrid(&ctx, canvasSize, center, frame)
                        paintRing(&ctx, center, frame)
                    }
                    Circle()
                        .fill(RGBA(.white).lerp(RGBA(target), frame.discReveal).color())
                        .frame(width: Self.discRadius * 2, height: Self.discRadius * 2)
                        .shadowLayers(Circle(), frame.shadow > 0 ? [
                            BoxShadow(color: Color(.sRGB, red: 0, green: 8 / 255, blue: 20 / 255, opacity: 0.42 * frame.shadow), blurRadius: 28, offset: .offset(0, 10)),
                            BoxShadow(color: Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.18 * frame.shadow), spreadRadius: 1),
                        ] : [])
                        .scaleEffect(frame.discScale)
                        .position(center)
                    Image("logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: Self.logoSize, height: Self.logoSize)
                        .scaleEffect(frame.markScale)
                        .opacity(frame.mark)
                        .position(center)
                    Text("AGLIFT")
                        .style(TextStyle.googleFont(fontSize: Self.titleSize, fontWeight: .w700, color: .white, letterSpacing: titleSpacing, height: 26 / Self.titleSize))
                        .padding(.leading, titleSpacing)
                        .frame(width: size.width)
                        .opacity(frame.title)
                        .offset(y: center.y + 110)
                    Rectangle()
                        .fill(Color(hex: 0xFF4A7099))
                        .frame(width: 24, height: 1.3)
                        .scaleEffect(x: frame.ruleScale, y: 1)
                        .opacity(frame.rule)
                        .position(x: center.x, y: center.y + 148 + 0.65)
                    Text(L10n.splashSystemLabel.uppercased())
                        .style(TextStyle.googleFont(fontSize: AppFontSize.caption, fontWeight: .w600, color: Color(.sRGB, red: 184 / 255, green: 210 / 255, blue: 236 / 255, opacity: 0.78), letterSpacing: Self.labelSpacing, height: 14 / 11))
                        .padding(.leading, Self.labelSpacing)
                        .frame(width: size.width)
                        .opacity(frame.label)
                        .offset(y: center.y + 160 + frame.labelShift)
                    Text(appVersion)
                        .style(TextStyle.googleFont(fontSize: AppFontSize.caption, fontWeight: .w500, color: Color.white.withValues(alpha: 0.38), letterSpacing: 0.9))
                        .frame(width: size.width)
                        .opacity(frame.version)
                        .offset(y: versionBaseline - 11 * AppFont.textScale(dynamicTypeSize) * AppFont.fontAscent)
                }
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(hideStatusBar)
        .persistentSystemOverlays(hideStatusBar ? .hidden : .automatic)
        .onAppear {
            if reduceMotion == nil { reduceMotion = accessibilityReduceMotion }
        }
        .task {
            if reduceMotion == nil { reduceMotion = accessibilityReduceMotion }
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            appVersion = "v\(version)"
            await navigate()
        }
    }

    private func paintBackdrop(_ ctx: inout GraphicsContext, _ size: CGSize, _ center: CGPoint, _ frame: SplashFrame) {
        guard frame.backdrop > 0 else { return }
        let rect = Path(CGRect(origin: .zero, size: size))
        var layer = ctx
        layer.opacity = frame.backdrop
        layer.drawLayer { inner in
            inner.fill(rect, with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color(.sRGB, red: 0, green: 58 / 255, blue: 110 / 255, opacity: 0.95), location: 0),
                    .init(color: Color(.sRGB, red: 0, green: 40 / 255, blue: 79 / 255, opacity: 0), location: 0.46),
                    .init(color: Color(.sRGB, red: 0, green: 15 / 255, blue: 33 / 255, opacity: 0.9), location: 1),
                ]),
                startPoint: CGPoint(x: center.x, y: 0),
                endPoint: CGPoint(x: center.x, y: size.height)
            ))
            inner.fill(rect, with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.30), location: 0),
                    .init(color: Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0.10), location: 122.0 / 216.0),
                    .init(color: Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0), location: 1),
                ]),
                center: center,
                startRadius: 0,
                endRadius: 216
            ))
        }
    }

    private func paintGrid(_ ctx: inout GraphicsContext, _ size: CGSize, _ center: CGPoint, _ frame: SplashFrame) {
        guard frame.grid > 0 else { return }
        let radius = frame.gridRadius
        let circle = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let bounds = circle.intersection(CGRect(origin: .zero, size: size))
        ctx.drawLayer { clipped in
            clipped.clip(to: Path(ellipseIn: circle))
            clipped.drawLayer { inner in
                paintLines(&inner, size, center, 24, Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.045))
                paintLines(&inner, size, center, 96, Color(.sRGB, red: 150 / 255, green: 190 / 255, blue: 230 / 255, opacity: 0.11))
                inner.blendMode = .destinationIn
                inner.fill(Path(bounds), with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(.sRGB, red: 0, green: 0, blue: 0, opacity: frame.grid), location: 0),
                        .init(color: Color(.sRGB, red: 0, green: 0, blue: 0, opacity: frame.grid), location: 103.0 / 319.0),
                        .init(color: Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 0), location: 1),
                    ]),
                    center: center,
                    startRadius: 0,
                    endRadius: 319
                ))
            }
        }
    }

    private func paintLines(_ ctx: inout GraphicsContext, _ size: CGSize, _ center: CGPoint, _ step: CGFloat, _ color: Color) {
        var path = Path()
        var n = Int(((-1 - center.x) / step).rounded(.down)) + 1
        while center.x + CGFloat(n) * step < size.width {
            path.addRect(CGRect(x: center.x + CGFloat(n) * step, y: 0, width: 1, height: size.height))
            n += 1
        }
        n = Int(((-1 - center.y) / step).rounded(.down)) + 1
        while center.y + CGFloat(n) * step < size.height {
            path.addRect(CGRect(x: 0, y: center.y + CGFloat(n) * step, width: size.width, height: 1))
            n += 1
        }
        ctx.fill(path, with: .color(color))
    }

    private func paintRing(_ ctx: inout GraphicsContext, _ center: CGPoint, _ frame: SplashFrame) {
        guard frame.ring > 0 else { return }
        var ring = ctx
        ring.translateBy(x: center.x, y: center.y)
        ring.scaleBy(x: frame.ringScale, y: frame.ringScale)
        for k in 0..<12 {
            let color = Self.arcIdle.lerp(Self.arcLit[k], frame.arcs[k])
            let pulse = k == 9 ? frame.pulse : 1.0
            var arc = Path()
            arc.addArc(center: .zero, radius: 71.5, startAngle: .degrees(-87 + Double(k) * 30), endAngle: .degrees(-87 + Double(k) * 30 + 24), clockwise: false)
            ring.stroke(arc, with: .color(color.color(alpha: pulse * frame.ring)), style: StrokeStyle(lineWidth: 6, lineCap: .butt))
        }
    }

    private func navigate() async {
        let versionCheck = versionProvider.start()
        auth.checkAuthStatus()

        var resolved: AppRoot
        if !auth.isAuthenticated {
            resolved = .login
        } else if entityProvider.hasEntity {
            if let entity = entityProvider.selectedEntity, let companyId = entity.companyId {
                await permProvider.fetchPermissions(userId: entity.id, companyId: companyId)
            }
            resolved = .dashboard
        } else {
            let goToDashboard = await entityProvider.fetchAndAutoSelect()
            if goToDashboard {
                if let entity = entityProvider.selectedEntity, let companyId = entity.companyId {
                    await permProvider.fetchPermissions(userId: entity.id, companyId: companyId)
                }
                resolved = .dashboard
            } else {
                resolved = .entity
            }
        }

        let decision = await versionCheck.value
        if decision.forceUpdate, let payload = decision.payload {
            resolved = .updateRequired(payload: payload, currentVersion: decision.currentVersion)
        }

        destination = resolved
        workDoneAt = max(0, Date().timeIntervalSince(start))

        guard let navigateAt = timeline.navigateAt else { return }
        let wait = navigateAt - Date().timeIntervalSince(start)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }

        if AppRouter.shared.root == .splash {
            hideStatusBar = false
            if resolved == .login {
                LoginScreen.introPending = true
                AppRouter.shared.setRoot(.login, animated: false)
            } else {
                AppRouter.shared.setRoot(resolved, transition: .splashReveal)
            }
        }
    }
}
