import SwiftUI

struct EntityScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AuthViewModel.self) private var auth
    @Environment(EntityViewModel.self) private var provider
    @Environment(PermissionViewModel.self) private var permProvider
    @State private var risen = EntityRiseLedger()

    private func selectAndEnter(_ entity: EntityModel) {
        permProvider.resetState()
        provider.selectEntity(entity)
        if let companyId = entity.companyId {
            Task { await permProvider.fetchPermissions(userId: entity.id, companyId: companyId, force: true) }
        }
        AppRouter.shared.setRoot(.dashboard)
    }

    private func logout() async {
        permProvider.clearPermissions()
        await auth.logout()
        provider.clearEntity()
        AppRouter.shared.setRoot(.login)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                if provider.isLoading {
                    loading
                } else if provider.errorMessage != nil {
                    errorView
                } else if provider.entities.isEmpty {
                    emptyView
                } else {
                    list
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .statusBarStyle(AppGlass.of(colorScheme).isDark ? .lightContent : .darkContent)
        .task { await provider.fetchWorkspaces() }
    }

    private var header: some View {
        let displayName = provider.selectedEntity?.userName ?? auth.currentUser?.name ?? L10n.defaultUserName
        let steel = Color(hex: 0xFFB8D2EC)
        let glass = AppGlass.of(colorScheme)
        let dark = glass.isDark
        let subtle = dark ? steel : glass.ink2
        return HStack(spacing: 0) {
            Text(entityPersonInitials(displayName))
                .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: Color(hex: 0xFF00284F)))
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(Color.white)
                        .boxShadow(color: dark ? .clear : Color(.sRGB, red: 30 / 255, green: 50 / 255, blue: 110 / 255, opacity: 0.22), blurRadius: 12, offset: .offset(0, 4))
                )
            Spacer().frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.entityGreeting)
                    .style(TextStyle(fontSize: AppFontSize.body, color: subtle))
                Spacer().frame(height: 1)
                Text(displayName)
                    .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w700, color: glass.ink, letterSpacing: -0.2))
                    .lineLimit(1)
                if let email = auth.currentUser?.email, !email.isEmpty {
                    Spacer().frame(height: 2)
                    Text(email)
                        .style(TextStyle(fontSize: AppFontSize.small, color: subtle))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(width: 10)
            HStack(spacing: 6) {
                Icon(Icons.logout_rounded, size: 15, color: dark ? .white : glass.ink)
                Text(L10n.logout)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: dark ? .white : glass.ink))
            }
            .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 6))
            .padding(1)
            .background(Capsule().fill(dark ? Color.white.withValues(alpha: 0.12) : glass.track))
            .overlay(Capsule().strokeBorder(dark ? Color(.sRGB, red: 150 / 255, green: 190 / 255, blue: 230 / 255, opacity: 0.35) : glass.sep, lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .pressable { Task { await logout() } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.logout)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { Task { await logout() } }
        }
        .padding(EdgeInsets(top: 20, leading: 24, bottom: 24, trailing: 16))
        .frame(maxWidth: .infinity)
        .background(
            GlassSurface(borderRadius: .vertical(bottom: 28), fill: glass.bar, blur: 24) {
                Color.clear
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(RadialGradient(
                                colors: [Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: dark ? 0.45 : 0.22), Color(.sRGB, red: 74 / 255, green: 112 / 255, blue: 153 / 255, opacity: 0)],
                                center: .center,
                                startRadius: 0,
                                endRadius: 110
                            ))
                            .frame(width: 220, height: 220)
                            .offset(x: 60, y: -70)
                    }
                    .overlay(alignment: .topTrailing) {
                        EntityHeaderGauge(day: !dark)
                            .frame(width: 190, height: 190)
                            .opacity(0.5)
                            // Cincin digeser ke bawah bilah status dan mengelilingi tombol Keluar
                            // (jarak ≥ 11pt), supaya tidak melintas di belakang ikon status/tombol.
                            .offset(x: 34, y: Presenter.windowSafeAreaInsets().top - 10)
                    }
            }
            .ignoresSafeArea(edges: .top)
        )
    }

    private var sectionHeader: some View {
        let glass = AppGlass.of(colorScheme)
        return VStack(alignment: .leading, spacing: 0) {
            Text(L10n.entitySelectTitle)
                .style(TextStyle(fontSize: AppFontSize.display, fontWeight: .w800, color: glass.isDark ? glass.ink : Color(hex: 0xFF00284F), letterSpacing: -0.3))
            Spacer().frame(height: 4)
            Text(L10n.entitySelectSubtitle)
                .style(TextStyle(fontSize: AppFontSize.body, color: glass.ink2))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var loading: some View {
        ScrollView {
            VStack(spacing: 0) {
                sectionHeader
                Spacer().frame(height: 20)
                ForEach(0..<3, id: \.self) { _ in skeletonCard }
            }
            .padding(EdgeInsets(top: 24, leading: 24, bottom: 0, trailing: 24))
        }
    }

    private var skeletonCard: some View {
        GlassSurface(padding: EdgeInsets.all(16), height: 84) {
            HStack(spacing: 0) {
                shimmerBox(52, 52, radius: 14)
                Spacer().frame(width: 16)
                VStack(alignment: .leading, spacing: 0) {
                    shimmerBox(12, 140)
                    Spacer().frame(height: 8)
                    shimmerBox(12, 60)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.bottom, 12)
    }

    private func shimmerBox(_ height: CGFloat, _ width: CGFloat, radius: CGFloat = 8) -> some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(AppGlass.of(colorScheme).track)
            .frame(width: width, height: height)
    }

    private var errorView: some View {
        GlassSurface(padding: EdgeInsets(top: 28, leading: 16, bottom: 24, trailing: 16)) {
            VStack(spacing: 0) {
                Icon(Icons.wifi_off_rounded, size: 30, color: AppColors.error)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(AppColors.error.withValues(alpha: 0.1)))
                Spacer().frame(height: 16)
                Text(L10n.entityLoadFailed)
                    .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w600, color: AppGlass.of(colorScheme).ink))
                Spacer().frame(height: 6)
                Text(provider.errorMessage ?? "")
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                    .multilineTextAlignment(.center)
                Spacer().frame(height: 24)
                CustomButton(label: L10n.retry, onPressed: { Task { await provider.fetchWorkspaces() } }, icon: Icons.refresh_rounded)
            }
        }
        .padding(24)
    }

    private var emptyView: some View {
        GlassSurface(padding: EdgeInsets(top: 28, leading: 16, bottom: 24, trailing: 16)) {
            VStack(spacing: 0) {
                Icon(Icons.business_outlined, size: 30, color: AppGlass.of(colorScheme).accentInk(AppColors.primary))
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(AppColors.primary.withValues(alpha: 0.1)))
                Spacer().frame(height: 16)
                Text(L10n.entityEmpty)
                    .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w600, color: AppGlass.of(colorScheme).ink))
                Spacer().frame(height: 6)
                Text(L10n.entityEmptyDesc)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                    .multilineTextAlignment(.center)
                Spacer().frame(height: 24)
                CustomButton(label: L10n.reload, onPressed: { Task { await provider.fetchWorkspaces() } }, icon: Icons.refresh_rounded)
            }
        }
        .padding(24)
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                sectionHeader
                    .modifier(EntityRiseIn(index: 0, ledger: risen))
                Spacer().frame(height: 20)
                ForEach(Array(provider.entities.enumerated()), id: \.element.id) { i, entity in
                    entityCard(entity)
                        .modifier(EntityRiseIn(index: i + 1, ledger: risen))
                }
            }
            .padding(24)
        }
    }

    private func entityCard(_ entity: EntityModel) -> some View {
        let glass = AppGlass.of(colorScheme)
        return GlassSurface(padding: EdgeInsets.all(16)) {
            HStack(spacing: 0) {
                Text(entityCompanyInitials(entity.companyName))
                    .style(TextStyle(fontSize: AppFontSize.heading, fontWeight: .w800, color: .white, letterSpacing: 0.5))
                    .frame(width: 52, height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(LinearGradient(
                                colors: entityBadgeGradients[(entity.companyId ?? entity.id) % entityBadgeGradients.count],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                    )
                Spacer().frame(width: 16)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entity.companyName)
                        .style(TextStyle(fontSize: AppFontSize.title, fontWeight: .w600, color: glass.ink))
                    Spacer().frame(height: 4)
                    Text(entity.appName)
                        .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: glass.ink2, letterSpacing: 0.5))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 6).fill(glass.inset))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(glass.sep, lineWidth: 1))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(width: 8)
                Icon(Icons.chevron_right_rounded, size: 18, color: glass.ink2)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(glass.inset))
                    .overlay(Circle().strokeBorder(glass.sep, lineWidth: 1))
            }
        }
        .contentShape(Rectangle())
        .pressable(scale: true) { selectAndEnter(entity) }
        .padding(.bottom, 12)
    }
}

private let entityBadgeGradients: [[Color]] = [
    [Color(hex: 0xFF0A3463), Color(hex: 0xFF00284F)],
    [Color(hex: 0xFF26A69A), Color(hex: 0xFF00695C)],
    [Color(hex: 0xFF1D82F5), Color(hex: 0xFF0A3463)],
    [Color(hex: 0xFFFFA726), Color(hex: 0xFFE65100)],
    [Color(hex: 0xFF29B6F6), Color(hex: 0xFF01579B)],
    [Color(hex: 0xFFEC407A), Color(hex: 0xFF880E4F)],
    [Color(hex: 0xFF66BB6A), Color(hex: 0xFF1B5E20)],
]

private let entityLegalPrefixes: Set<String> = ["PT", "CV", "UD", "PD", "TBK", "PERSERO", "FA"]

private func entityCompanyInitials(_ name: String) -> String {
    let words = name
        .split(whereSeparator: { $0.isWhitespace })
        .map { String($0.filter { $0.isLetter || $0.isNumber }) }
        .filter { !$0.isEmpty && !entityLegalPrefixes.contains($0.uppercased()) }
    if words.isEmpty {
        let trimmed = name.trimmed
        return trimmed.isEmpty ? "?" : String(trimmed.first!).uppercased()
    }
    if words.count == 1 { return String(words[0].prefix(2)).uppercased() }
    return (String(words[0].first!) + String(words[1].first!)).uppercased()
}

private func entityPersonInitials(_ name: String) -> String {
    let parts = name.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    guard let first = parts.first?.first else { return "?" }
    if parts.count == 1 { return String(first).uppercased() }
    return (String(first) + String(parts[1].first!)).uppercased()
}

private struct EntityHeaderGauge: View {
    let day: Bool

    private static let lit: [Color] = [
        Color(hex: 0xFF7D9BBB), Color(hex: 0xFF96B1CC), Color(hex: 0xFFB0C7DD), Color(hex: 0xFFC9DCEE),
    ]

    var body: some View {
        Canvas { ctx, size in
            let scale = size.width / 128
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            for k in 0..<12 {
                var arc = Path()
                arc.addArc(center: center, radius: 54.5 * scale, startAngle: .degrees(-87 + Double(k) * 30), endAngle: .degrees(-87 + Double(k) * 30 + 24), clockwise: false)
                let color = k < Self.lit.count
                    ? (day ? Color.lerp(Self.lit[k], Color(hex: 0xFF00284F), 0.35) : Self.lit[k])
                    : (day ? Color(.sRGB, red: 0, green: 40 / 255, blue: 79 / 255, opacity: 0.10) : Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.18))
                ctx.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 5 * scale, lineCap: .butt))
            }
        }
        .allowsHitTesting(false)
    }
}

private final class EntityRiseLedger {
    var done: Set<Int> = []
}

private struct EntityRiseIn: ViewModifier {
    let index: Int
    let ledger: EntityRiseLedger
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double

    init(index: Int, ledger: EntityRiseLedger) {
        self.index = index
        self.ledger = ledger
        _progress = State(initialValue: ledger.done.contains(index) ? 1 : 0)
    }

    func body(content: Content) -> some View {
        content
            .modifier(EntityRiseEffect(progress: progress))
            .onAppear {
                if ledger.done.contains(index) { return }
                ledger.done.insert(index)
                if reduceMotion {
                    progress = 1
                    return
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.09 * Double(min(index, 6))) {
                    withAnimation(.linear(duration: 0.45)) { progress = 1 }
                }
            }
    }
}

private struct EntityRiseEffect: ViewModifier, Animatable {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let v = CubicCurve(a: 0.2, b: 0.9, c: 0.3, d: 1.1).transform(progress)
        content
            .opacity(min(1, max(0, progress)))
            .offset(y: 14 * (1 - v))
    }
}
