import SwiftUI

enum Responsive {
    static let tabletBreakpoint: CGFloat = 600
    static let maxContent: CGFloat = 800
    static let maxNav: CGFloat = 640

    static func isTablet(width: CGFloat) -> Bool { width >= tabletBreakpoint }

    static func hPad(width: CGFloat) -> CGFloat { isTablet(width: width) ? 24 : 16 }
}

private struct ScreenSizeKey: EnvironmentKey {
    static let defaultValue: CGSize = UIScreen.main.bounds.size
}

private struct SafeAreaKey: EnvironmentKey {
    static let defaultValue: EdgeInsets = EdgeInsets()
}

extension EnvironmentValues {
    var screenSize: CGSize {
        get { self[ScreenSizeKey.self] }
        set { self[ScreenSizeKey.self] = newValue }
    }

    var screenPadding: EdgeInsets {
        get { self[SafeAreaKey.self] }
        set { self[SafeAreaKey.self] = newValue }
    }

    var safeBottom: CGFloat {
        let bottom = screenPadding.bottom
        return bottom > Presenter.windowSafeAreaInsets().bottom ? 0 : bottom
    }
}

struct MediaQuery {
    let size: CGSize
    let padding: EdgeInsets

    var isLandscape: Bool { size.width > size.height }
    var isTablet: Bool { size.width >= Responsive.tabletBreakpoint }
    var shortestSide: CGFloat { min(size.width, size.height) }
}

extension View {
    func constrainForTablet(_ maxWidth: CGFloat = Responsive.maxContent) -> some View {
        modifier(TabletConstrain(maxWidth: maxWidth))
    }
}

private struct TabletConstrain: ViewModifier {
    @Environment(\.screenSize) private var size
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        if Responsive.isTablet(width: size.width) {
            content.frame(maxWidth: maxWidth).frame(maxWidth: .infinity)
        } else {
            content
        }
    }
}
