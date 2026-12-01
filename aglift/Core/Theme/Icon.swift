import SwiftUI

struct IconData: Hashable {
    let codePoint: UInt32

    init(_ codePoint: UInt32) {
        self.codePoint = codePoint
    }

    var glyph: String {
        UnicodeScalar(codePoint).map { String(Character($0)) } ?? ""
    }
}

private struct IconColorKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

private struct IconSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = 24
}

extension EnvironmentValues {
    var iconColor: Color? {
        get { self[IconColorKey.self] }
        set { self[IconColorKey.self] = newValue }
    }

    var iconSize: CGFloat {
        get { self[IconSizeKey.self] }
        set { self[IconSizeKey.self] = newValue }
    }
}

extension View {
    func iconTheme(color: Color? = nil, size: CGFloat? = nil) -> some View {
        transformEnvironment(\.iconColor) { if let color { $0 = color } }
            .transformEnvironment(\.iconSize) { if let size { $0 = size } }
    }
}

struct Icon: View {
    @Environment(\.iconColor) private var inheritedColor
    @Environment(\.iconSize) private var inheritedSize
    @Environment(\.colorScheme) private var colorScheme

    let icon: IconData?
    let size: CGFloat?
    let color: Color?

    init(_ icon: IconData?, size: CGFloat? = nil, color: Color? = nil) {
        self.icon = icon
        self.size = size
        self.color = color
    }

    var body: some View {
        let s = size ?? inheritedSize
        let c = color ?? inheritedColor ?? (colorScheme == .dark ? Color.white : Color(hex: 0xDD000000))
        Text(verbatim: icon?.glyph ?? "")
            .font(.custom("MaterialIcons-Regular", fixedSize: s))
            .foregroundStyle(c)
            .frame(width: s, height: s)
            .fixedSize()
            .accessibilityHidden(true)
    }
}
