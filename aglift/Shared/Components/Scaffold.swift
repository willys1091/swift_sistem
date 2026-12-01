import SwiftUI

struct Scaffold<AppBar: View, Content: View, BottomBar: View, FAB: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color? = nil
    @ViewBuilder var appBar: () -> AppBar
    @ViewBuilder var content: () -> Content
    @ViewBuilder var bottomNavigationBar: () -> BottomBar
    @ViewBuilder var floatingActionButton: () -> FAB

    init(
        backgroundColor: Color? = nil,
        @ViewBuilder appBar: @escaping () -> AppBar = { EmptyView() },
        @ViewBuilder body: @escaping () -> Content,
        @ViewBuilder bottomNavigationBar: @escaping () -> BottomBar = { EmptyView() },
        @ViewBuilder floatingActionButton: @escaping () -> FAB = { EmptyView() }
    ) {
        self.backgroundColor = backgroundColor
        self.appBar = appBar
        self.content = body
        self.bottomNavigationBar = bottomNavigationBar
        self.floatingActionButton = floatingActionButton
    }

    var body: some View {
        VStack(spacing: 0) {
            appBar()
                .zIndex(1)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            bottomNavigationBar()
        }
        .overlay(alignment: .bottomTrailing) {
            floatingActionButton()
                .padding(16)
        }
        .background((backgroundColor ?? MaterialScheme.of(colorScheme).scaffoldBackground).ignoresSafeArea())
    }
}

struct SafeAreaReader: ViewModifier {
    func body(content: Content) -> some View {
        GeometryReader { proxy in
            content
                .environment(\.screenPadding, proxy.safeAreaInsets)
                .environment(\.screenSize, CGSize(
                    width: proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing,
                    height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
                ))
        }
    }
}

extension View {
    func readSafeArea() -> some View {
        modifier(SafeAreaReader())
    }
}
