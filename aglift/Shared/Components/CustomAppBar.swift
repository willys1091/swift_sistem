import SwiftUI

struct BlurView: UIViewRepresentable {
    var style: UIBlurEffect.Style = .systemUltraThinMaterial

    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}

struct CustomAppBar<Actions: View, Leading: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var showBack = true
    var backgroundColor: Color? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var actions: () -> Actions

    init(
        title: String,
        showBack: Bool = true,
        backgroundColor: Color? = nil,
        onBack: (() -> Void)? = nil,
        @ViewBuilder leading: @escaping () -> Leading = { EmptyView() },
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() }
    ) {
        self.title = title
        self.showBack = showBack
        self.backgroundColor = backgroundColor
        self.onBack = onBack
        self.leading = leading
        self.actions = actions
    }

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if Leading.self != EmptyView.self {
                    leading().frame(width: 56, height: 56)
                } else if showBack {
                    BackButtonIcon(color: isDark ? .white : AppColors.textPrimary) {
                        if let onBack { onBack() } else { AppRouter.shared.pop() }
                    }
                    .frame(width: 56, height: 56)
                }
                AppBarTitle(title: title, showBack: showBack, isDark: isDark)
                    .padding(.leading, 16)
                Spacer(minLength: 0)
                HStack(spacing: 0) { actions() }
                    .iconTheme(color: isDark ? .white : AppColors.textPrimary)
            }
            .frame(height: 56)
            Spacer().frame(height: 1.5)
        }
        .background(
            GlassBarBackground(color: backgroundColor)
                .ignoresSafeArea(edges: .top)
        )
        .statusBarStyle(isDark ? .lightContent : .darkContent)
    }
}

struct BackButtonIcon: View {
    var color: Color
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Icon(Icons.arrow_back_ios_new_rounded, size: 24, color: color)
                .frame(width: 48, height: 48)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: color, radius: 24))
    }
}

private struct AppBarTitle: View {
    let title: String
    let showBack: Bool
    let isDark: Bool

    var body: some View {
        let titleText = Text(title)
            .style(TextStyle.appBarTitle.copyWith(fontWeight: .w700, color: isDark ? .white : (showBack ? AppColors.textPrimary : Color(hex: 0xFF00386B)), letterSpacing: -0.3))
            .lineLimit(1)
        if showBack {
            titleText
        } else {
            HStack(spacing: 8) {
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .padding(5) // luar-skala: (30 - 2 - 18) / 2, logo 18 di lingkaran 30 bergaris 1
                    .padding(1)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().strokeBorder(isDark ? Color.clear : AppColors.grey200, lineWidth: 1))
                    .shadowLayers(Circle(), [
                        BoxShadow(color: Color(hex: 0xFF00284F).withValues(alpha: isDark ? 0.4 : 0.10), blurRadius: 6, offset: .offset(0, 2)),
                    ])
                    .frame(width: 30, height: 30)
                titleText
            }
        }
    }
}

struct MaterialAppBar<Title: View, Actions: View, Leading: View, Bottom: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color? = nil
    var foregroundColor: Color? = nil
    var showBack = true
    var centerTitle = false
    var toolbarHeight: CGFloat = 56
    var titleSpacing: CGFloat = 16
    var elevationShadow = false
    var systemOverlayStyle: UIStatusBarStyle? = nil
    var flexibleSpace: AnyView? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var title: () -> Title
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var actions: () -> Actions
    @ViewBuilder var bottom: () -> Bottom

    init(
        backgroundColor: Color? = nil,
        foregroundColor: Color? = nil,
        showBack: Bool = true,
        centerTitle: Bool = false,
        toolbarHeight: CGFloat = 56,
        titleSpacing: CGFloat = 16,
        elevationShadow: Bool = false,
        systemOverlayStyle: UIStatusBarStyle? = nil,
        flexibleSpace: AnyView? = nil,
        onBack: (() -> Void)? = nil,
        @ViewBuilder title: @escaping () -> Title,
        @ViewBuilder leading: @escaping () -> Leading = { EmptyView() },
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() },
        @ViewBuilder bottom: @escaping () -> Bottom = { EmptyView() }
    ) {
        self.backgroundColor = backgroundColor
        self.foregroundColor = foregroundColor
        self.showBack = showBack
        self.centerTitle = centerTitle
        self.toolbarHeight = toolbarHeight
        self.titleSpacing = titleSpacing
        self.elevationShadow = elevationShadow
        self.systemOverlayStyle = systemOverlayStyle
        self.flexibleSpace = flexibleSpace
        self.onBack = onBack
        self.title = title
        self.leading = leading
        self.actions = actions
        self.bottom = bottom
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let scheme = MaterialScheme.of(colorScheme)
        let fg = foregroundColor ?? (isDark ? Color.white : AppColors.textPrimary)
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 0) {
                    if Leading.self != EmptyView.self {
                        leading().frame(minWidth: 56, minHeight: toolbarHeight)
                    } else if showBack {
                        BackButtonIcon(color: fg) {
                            if let onBack { onBack() } else { AppRouter.shared.pop() }
                        }
                        .frame(width: 56, height: toolbarHeight)
                    }
                    if !centerTitle {
                        title()
                            .replaceDefaultTextStyle(TextStyle.appBarTitle.copyWith(color: fg))
                            .padding(.leading, titleSpacing)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 0) { actions() }
                        .iconTheme(color: fg)
                }
                if centerTitle {
                    title()
                        .replaceDefaultTextStyle(TextStyle.appBarTitle.copyWith(color: fg))
                        .lineLimit(1)
                        .padding(.horizontal, 72)
                }
            }
            .frame(height: toolbarHeight)
            bottom()
        }
        .background(
            ZStack {
                (backgroundColor ?? scheme.appBarBackground)
                    .shadow(color: elevationShadow ? .black.opacity(0.15) : .clear, radius: 3, y: 1)
                if let flexibleSpace {
                    flexibleSpace
                }
            }
            .ignoresSafeArea(edges: .top)
        )
        .statusBarStyle(systemOverlayStyle ?? (isDark ? .lightContent : .darkContent))
    }
}
