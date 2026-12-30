import SwiftUI
import UIKit

enum FontWeight: Int {
    case w100 = 100, w200 = 200, w300 = 300, w400 = 400, w500 = 500, w600 = 600, w700 = 700, w800 = 800, w900 = 900

    static let normal = FontWeight.w400
    static let bold = FontWeight.w700

    var interName: String {
        switch self {
        case .w100, .w200, .w300, .w400: return "Inter-Regular"
        case .w500: return "Inter-Medium"
        case .w600: return "Inter-SemiBold"
        case .w700: return "Inter-Bold"
        case .w800, .w900: return "Inter-ExtraBold"
        }
    }
}

enum AppFont {
    static let ascentDescentRatio: CGFloat = 1.2099609375
    static let fontAscent: CGFloat = 2728.0 / 2816.0
    static let fontLineHeight: CGFloat = 3408.0 / 2816.0
    static let useDeclaredWeights = false

    static func inter(_ size: CGFloat, _ weight: FontWeight = .w400) -> Font {
        Font.custom(weight.interName, size: size)
    }

    static func fakeItalic(_ name: String, size: CGFloat) -> Font {
        let descriptor = UIFontDescriptor(name: name, size: size)
            .withMatrix(CGAffineTransform(a: 1, b: 0, c: 0.25, d: 1, tx: 0, ty: 0))
        return Font(UIFont(descriptor: descriptor, size: size) as CTFont)
    }

    static func textScale(_ dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        let body: CGFloat
        switch dynamicTypeSize {
        case .xSmall: body = 14
        case .small: body = 15
        case .medium: body = 16
        case .large: body = 17
        case .xLarge: body = 19
        case .xxLarge: body = 21
        case .xxxLarge: body = 23
        case .accessibility1: body = 28
        case .accessibility2: body = 33
        case .accessibility3: body = 40
        case .accessibility4: body = 47
        case .accessibility5: body = 53
        @unknown default: body = 17
        }
        return body / 17
    }

    static func uiInter(_ size: CGFloat, _ weight: FontWeight = .w400) -> UIFont {
        UIFont(name: weight.interName, size: size) ?? .systemFont(ofSize: size)
    }

    static func fakeBoldName(family: FontWeight, size: CGFloat) -> String {
        let base = family == .w500 ? "Medium" : "Regular"
        let bucket: String
        if size < 12.5 { bucket = "S" } else if size < 16.5 { bucket = "M" } else if size < 22.5 { bucket = "L" } else { bucket = "XL" }
        return "InterFB-\(base)\(bucket)"
    }

    static func flutterFontName(family: FontWeight, requested: FontWeight, size: CGFloat) -> String {
        let fileWeight: FontWeight = family.rawValue <= 400 ? .w400 : family
        if requested.rawValue >= 600 && requested.rawValue - fileWeight.rawValue >= 200 && fileWeight.rawValue <= 500 {
            return fakeBoldName(family: fileWeight, size: size)
        }
        return fileWeight.interName
    }

    static func registerFonts() {
        let fakeBold = ["Regular", "Medium"].flatMap { w in ["S", "M", "L", "XL"].map { "InterFB-\(w)\($0)" } }
        let names = ["Inter-Regular", "Inter-Medium", "Inter-SemiBold", "Inter-Bold", "Inter-ExtraBold"] + fakeBold
        for name in names where UIFont(name: name, size: 12) == nil {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        if UIFont(name: "MaterialIcons-Regular", size: 12) == nil,
           let url = Bundle.main.url(forResource: "MaterialIcons-Regular", withExtension: "otf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

enum TextDecoration {
    case none, lineThrough, underline
}

struct TextStyle: Equatable {
    var fontSize: CGFloat?
    var fontWeight: FontWeight?
    var fontFamily: FontWeight?
    var color: Color?
    var letterSpacing: CGFloat?
    var height: CGFloat?
    var decoration: TextDecoration?
    var decorationColor: Color?
    var italic: Bool?

    init(
        fontSize: CGFloat? = nil,
        fontWeight: FontWeight? = nil,
        fontFamily: FontWeight? = nil,
        color: Color? = nil,
        letterSpacing: CGFloat? = nil,
        height: CGFloat? = nil,
        decoration: TextDecoration? = nil,
        decorationColor: Color? = nil,
        italic: Bool? = nil
    ) {
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.fontFamily = fontFamily
        self.color = color
        self.letterSpacing = letterSpacing
        self.height = height
        self.decoration = decoration
        self.decorationColor = decorationColor
        self.italic = italic
    }

    func merge(_ other: TextStyle?) -> TextStyle {
        guard let other else { return self }
        return TextStyle(
            fontSize: other.fontSize ?? fontSize,
            fontWeight: other.fontWeight ?? fontWeight,
            fontFamily: other.fontFamily ?? fontFamily,
            color: other.color ?? color,
            letterSpacing: other.letterSpacing ?? letterSpacing,
            height: other.height ?? height,
            decoration: other.decoration ?? decoration,
            decorationColor: other.decorationColor ?? decorationColor,
            italic: other.italic ?? italic
        )
    }

    func copyWith(
        fontSize: CGFloat? = nil,
        fontWeight: FontWeight? = nil,
        fontFamily: FontWeight? = nil,
        color: Color? = nil,
        letterSpacing: CGFloat? = nil,
        height: CGFloat? = nil,
        decoration: TextDecoration? = nil
    ) -> TextStyle {
        merge(TextStyle(fontSize: fontSize, fontWeight: fontWeight, fontFamily: fontFamily, color: color, letterSpacing: letterSpacing, height: height, decoration: decoration))
    }

    static func googleFont(fontSize: CGFloat? = nil, fontWeight: FontWeight = .w400, color: Color? = nil, letterSpacing: CGFloat? = nil, height: CGFloat? = nil) -> TextStyle {
        TextStyle(fontSize: fontSize, fontWeight: fontWeight, fontFamily: fontWeight, color: color, letterSpacing: letterSpacing, height: height)
    }

    static let bodyMedium = TextStyle(fontSize: 14, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0.25, height: 1.43)
    static let bodyLarge = TextStyle(fontSize: 16, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0.5, height: 1.5)
    static let bodySmall = TextStyle(fontSize: 12, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0.4, height: 1.33)
    static let labelLarge = TextStyle(fontSize: 14, fontWeight: .w500, fontFamily: .w500, letterSpacing: 0.1, height: 1.43)
    static let labelMedium = TextStyle(fontSize: 12, fontWeight: .w500, fontFamily: .w500, letterSpacing: 0.5, height: 1.33)
    static let labelSmall = TextStyle(fontSize: 11, fontWeight: .w500, fontFamily: .w500, letterSpacing: 0.5, height: 1.45)
    static let titleLarge = TextStyle(fontSize: 22, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0, height: 1.27)
    static let titleMedium = TextStyle(fontSize: 16, fontWeight: .w500, fontFamily: .w500, letterSpacing: 0.15, height: 1.5)
    static let titleSmall = TextStyle(fontSize: 14, fontWeight: .w500, fontFamily: .w500, letterSpacing: 0.1, height: 1.43)
    static let headlineSmall = TextStyle(fontSize: 24, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0, height: 1.33)
    static let headlineMedium = TextStyle(fontSize: 28, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0, height: 1.29)
    static let appBarTitle = TextStyle(fontSize: AppFontSize.heading, fontWeight: .w600, fontFamily: .w600, letterSpacing: 0, height: AppFont.ascentDescentRatio)
    static let elevatedButton = TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, fontFamily: .w600, letterSpacing: 0, height: AppFont.ascentDescentRatio)
    static let inputHint = TextStyle(fontSize: AppFontSize.body, fontWeight: .w400, fontFamily: .w400)
}

private struct DefaultTextStyleKey: EnvironmentKey {
    static let defaultValue: TextStyle = .bodyMedium
}

extension EnvironmentValues {
    var defaultTextStyle: TextStyle {
        get { self[DefaultTextStyleKey.self] }
        set { self[DefaultTextStyleKey.self] = newValue }
    }
}

struct FlutterTextStyleModifier: ViewModifier {
    @Environment(\.defaultTextStyle) private var inherited
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let style: TextStyle?
    var lineBox = true

    func body(content: Content) -> some View {
        let s = inherited.merge(style)
        let size = (s.fontSize ?? 14) * AppFont.textScale(dynamicTypeSize)
        let fontName = AppFont.useDeclaredWeights
            ? (s.fontWeight ?? .w400).interName
            : AppFont.flutterFontName(family: s.fontFamily ?? .w400, requested: s.fontWeight ?? .w400, size: size)
        let color = s.color ?? MaterialScheme.of(colorScheme).defaultText
        let font = s.italic == true ? AppFont.fakeItalic(fontName, size: size) : Font.custom(fontName, fixedSize: size)
        let styled = content
            .font(font)
            .tracking(s.letterSpacing ?? 0)
            .foregroundStyle(color)
            .strikethrough(s.decoration == .lineThrough, color: s.decorationColor ?? color)
            .underline(s.decoration == .underline, color: s.decorationColor ?? color)
        if lineBox {
            let natural = size * AppFont.fontLineHeight
            let line = s.height.map { size * $0 } ?? natural
            let rounded = line.rounded()
            let spacing = max(0, rounded - natural)
            FlutterLineBox(
                lineHeight: rounded,
                pitch: natural + spacing,
                natural: natural,
                baseline: (line - natural) / 2 + size * AppFont.fontAscent
            ) {
                styled.lineSpacing(spacing)
            }
        } else {
            let extra: CGFloat = s.height.map { max(0, size * ($0 - AppFont.ascentDescentRatio)) } ?? 0
            styled
                .lineSpacing(extra)
                .padding(.vertical, extra / 2)
        }
    }
}

struct FlutterLineBox: Layout {
    let lineHeight: CGFloat
    let pitch: CGFloat
    let natural: CGFloat
    let baseline: CGFloat

    private func lineCount(_ height: CGFloat) -> CGFloat {
        max(1, ((height - natural) / pitch).rounded() + 1)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: lineCount(size.height) * lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        let childProposal = ProposedViewSize(width: bounds.width, height: nil)
        let dimensions = child.dimensions(in: childProposal)
        child.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY + baseline - dimensions[VerticalAlignment.firstTextBaseline]),
            anchor: .topLeading,
            proposal: childProposal
        )
    }
}

extension View {
    func style(_ style: TextStyle?) -> some View {
        modifier(FlutterTextStyleModifier(style: style))
    }

    func style(_ style: TextStyle?, lineBox: Bool) -> some View {
        modifier(FlutterTextStyleModifier(style: style, lineBox: lineBox))
    }

    func style(
        fontSize: CGFloat? = nil,
        fontWeight: FontWeight? = nil,
        color: Color? = nil,
        letterSpacing: CGFloat? = nil,
        height: CGFloat? = nil,
        decoration: TextDecoration? = nil
    ) -> some View {
        modifier(FlutterTextStyleModifier(style: TextStyle(
            fontSize: fontSize,
            fontWeight: fontWeight,
            color: color,
            letterSpacing: letterSpacing,
            height: height,
            decoration: decoration
        )))
    }

    func defaultTextStyle(_ style: TextStyle) -> some View {
        transformEnvironment(\.defaultTextStyle) { current in
            current = current.merge(style)
        }
    }

    func replaceDefaultTextStyle(_ style: TextStyle) -> some View {
        environment(\.defaultTextStyle, style)
    }
}

enum TextStyles {
    static let h1 = TextStyle.googleFont(fontSize: 32, fontWeight: .w700, color: AppColors.textPrimary)
    static let h2 = TextStyle.googleFont(fontSize: 26, fontWeight: .w700, color: AppColors.textPrimary)
    static let h3 = TextStyle.googleFont(fontSize: 22, fontWeight: .w600, color: AppColors.textPrimary)
    static let h4 = TextStyle.googleFont(fontSize: 18, fontWeight: .w600, color: AppColors.textPrimary)
    static let h5 = TextStyle.googleFont(fontSize: 16, fontWeight: .w600, color: AppColors.textPrimary)
    static let h6 = TextStyle.googleFont(fontSize: 14, fontWeight: .w600, color: AppColors.textPrimary)

    static let bodyLarge = TextStyle.googleFont(fontSize: 16, fontWeight: .w400, color: AppColors.textPrimary)
    static let bodyMedium = TextStyle.googleFont(fontSize: 14, fontWeight: .w400, color: AppColors.textPrimary)
    static let bodySmall = TextStyle.googleFont(fontSize: 12, fontWeight: .w400, color: AppColors.textSecondary)

    static let label = TextStyle.googleFont(fontSize: 14, fontWeight: .w500, color: AppColors.textPrimary)
    static let caption = TextStyle.googleFont(fontSize: 11, fontWeight: .w400, color: AppColors.textSecondary, letterSpacing: 0.4)
    static let button = TextStyle.googleFont(fontSize: 15, fontWeight: .w600, color: AppColors.white)
}
