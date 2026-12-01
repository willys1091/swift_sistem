import SwiftUI

struct CenteredRefreshIndicator<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var color: Color = AppColors.primary
    var showSpinner = true
    let onRefresh: () async -> Void
    @ViewBuilder let content: () -> Content

    @State private var refreshing = false

    var body: some View {
        ZStack {
            content()
                .refreshable {
                    refreshing = true
                    await onRefresh()
                    refreshing = false
                }
            if refreshing && showSpinner {
                ZStack {
                    Circle()
                        .fill(colorScheme == .dark ? AppColors.darkSurface : Color.white)
                        .boxShadow(color: .black.withValues(alpha: 0.12), blurRadius: 12, offset: .offset(0, 4))
                    CircularProgressIndicator(color: color, strokeWidth: 2.5, size: 22)
                }
                .frame(width: 48, height: 48)
                .allowsHitTesting(false)
            }
        }
    }
}

enum RefreshControlAppearance {
    static func hideNativeSpinner() {
        UIRefreshControl.appearance().tintColor = .clear
    }
}
