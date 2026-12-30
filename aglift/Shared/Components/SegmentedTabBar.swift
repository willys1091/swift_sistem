import SwiftUI

/// Baris tab segmented di atas permukaan terang/kaca: jalur membulat (tinggi
/// 40) dengan pil aktif yang ikut bergeser mengikuti `tabValue`. Rupa sama
/// dengan `DetailTabBar` detail proyek, yang berada di atas header navy.
///
/// Tinggi total = 40 + `padding` atas-bawah; atur `padding` supaya tinggi
/// baris tab di layar pemakai tidak berubah.
struct SegmentedTabBar<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let count: Int
    let tabValue: CGFloat
    let warp: TabWarp?
    let padding: EdgeInsets
    let onTap: (Int) -> Void
    let label: (Int) -> Label

    init(
        count: Int,
        tabValue: CGFloat,
        warp: TabWarp? = nil,
        padding: EdgeInsets = EdgeInsets.fromLTRB(16, 0, 16, 8),
        onTap: @escaping (Int) -> Void,
        @ViewBuilder label: @escaping (Int) -> Label
    ) {
        self.count = count
        self.tabValue = tabValue
        self.warp = warp
        self.padding = padding
        self.onTap = onTap
        self.label = label
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let glass = AppGlass.of(colorScheme)
        let activeInk = isDark ? Colors.white : Color(hex: 0xFF00284F)
        let trackShape = RoundedRectangle(cornerRadius: 20)
        let indicatorShape = RoundedRectangle(cornerRadius: 16)
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                let t = warp.map { $0.labelDistance(i, barValue: tabValue) } ?? min(abs(tabValue - CGFloat(i)), 1)
                Button {
                    AppHaptics.play(.selection)
                    onTap(i)
                } label: {
                    // Yang tidak muat diperkecil, tidak dipotong.
                    label(i)
                        .replaceDefaultTextStyle(TextStyle.titleSmall.copyWith(
                            fontSize: AppFontSize.body,
                            fontWeight: t < 0.5 ? .w700 : .w500,
                            color: Color.lerp(activeInk, glass.ink2, Double(t))
                        ))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle(pressedOpacity: 0.08, pressedColor: activeInk, radius: 20))
            }
        }
        .frame(maxWidth: .infinity)
        .background {
            GeometryReader { proxy in
                let tabWidth = count > 0 ? proxy.size.width / CGFloat(count) : 0
                let clampedValue = min(max(tabValue, 0), CGFloat(max(count - 1, 0)))
                indicatorShape
                    .fill(isDark ? Colors.white.withValues(alpha: 0.18) : Colors.white)
                    .shadowLayers(
                        indicatorShape,
                        isDark ? [] : [BoxShadow(color: Color.black.withValues(alpha: 0.12), blurRadius: 6, offset: .offset(0, 2))]
                    )
                    .frame(width: max(0, tabWidth - 8), height: 32)
                    .offset(x: clampedValue * tabWidth + 4, y: 4)
            }
            .allowsHitTesting(false)
        }
        .background {
            trackShape
                .fill(isDark ? Colors.white.withValues(alpha: 0.08) : glass.track)
                .overlay { trackShape.strokeBorder(glass.sep, lineWidth: 1) }
                .allowsHitTesting(false)
        }
        .padding(padding)
    }
}

extension SegmentedTabBar where Label == AnyView {
    /// Tab berlabel teks saja.
    init(
        labels: [String],
        tabValue: CGFloat,
        warp: TabWarp? = nil,
        padding: EdgeInsets = EdgeInsets.fromLTRB(16, 0, 16, 8),
        onTap: @escaping (Int) -> Void
    ) {
        self.init(count: labels.count, tabValue: tabValue, warp: warp, padding: padding, onTap: onTap) { i in
            AnyView(Text(labels[i]).style(nil))
        }
    }
}
