import SwiftUI

struct ScrollOffsetTracker: ViewModifier {
    @Binding var offset: CGFloat

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, newValue in
            offset = newValue
        }
    }
}

extension View {
    func trackScrollOffset(_ offset: Binding<CGFloat>) -> some View {
        modifier(ScrollOffsetTracker(offset: offset))
    }
}

struct ScrollToTopButton: View {
    @Environment(\.screenPadding) private var screenPadding
    let offset: CGFloat
    var color: Color = AppColors.primary
    var showOffset: CGFloat = 300
    var bottom: CGFloat = 24
    var right: CGFloat = 16
    let onTap: () -> Void

    var body: some View {
        let show = offset > showOffset
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button(action: onTap) {
                    ZStack {
                        Circle()
                            .fill(color)
                            .boxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12, offset: .offset(0, 4))
                        Icon(Icons.keyboard_arrow_up_rounded, size: 22, color: .white)
                    }
                    .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .opacity(show ? 1 : 0)
                .allowsHitTesting(show)
                .animation(.linear(duration: 0.2), value: show)
                .padding(.trailing, right)
                .padding(.bottom, bottom)
            }
        }
    }
}
