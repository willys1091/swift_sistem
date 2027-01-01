import SwiftUI

enum InputBorder {
    case none
    case outline(radius: CGFloat = 4, color: Color? = nil, width: CGFloat = 1)
    case underline(color: Color? = nil, width: CGFloat = 1)
}

enum TextInputType {
    case text, multiline, number, phone, emailAddress, url, numberWithOptions, visiblePassword, datetime
}

enum TextInputAction {
    case done, next, search, send, go, newline
}

enum TextCapitalization {
    case none, words, sentences, characters
}

struct InputDecoration {
    var hintText: String? = nil
    var hintStyle: TextStyle? = nil
    var labelText: String? = nil
    var labelStyle: TextStyle? = nil
    var prefixIcon: AnyView? = nil
    var suffixIcon: AnyView? = nil
    var prefixText: String? = nil
    var suffixText: String? = nil
    var prefix: AnyView? = nil
    var filled: Bool? = nil
    var fillColor: Color? = nil
    var contentPadding: EdgeInsets? = nil
    var border: InputBorder? = nil
    var enabledBorder: InputBorder? = nil
    var focusedBorder: InputBorder? = nil
    var errorBorder: InputBorder? = nil
    var focusedErrorBorder: InputBorder? = nil
    var disabledBorder: InputBorder? = nil
    var errorText: String? = nil
    var errorStyle: TextStyle? = nil
    var helperText: String? = nil
    var counterText: String? = nil
    var isDense: Bool? = nil
    var isCollapsed: Bool? = nil
    var prefixIconMinWidth: CGFloat = 48
    var suffixIconMinWidth: CGFloat = 48
}

struct InputField: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var text: String
    var decoration = InputDecoration()
    var style: TextStyle? = nil
    var keyboardType: TextInputType = .text
    var textInputAction: TextInputAction? = nil
    var textCapitalization: TextCapitalization = .none
    var obscureText = false
    var obscurable = false
    var maxLines: Int? = 1
    var minLines: Int? = nil
    var maxLength: Int? = nil
    var enabled = true
    var readOnly = false
    var autofocus = false
    var cursorColor: Color? = nil
    var textAlign: TextAlignment = .leading
    var focus: FocusState<Bool>.Binding? = nil
    var onChanged: ((String) -> Void)? = nil
    var onSubmitted: ((String) -> Void)? = nil
    var onTap: (() -> Void)? = nil
    var textContentType: UITextContentType? = nil
    var focusTrigger: Int = 0
    var onFocusChange: ((Bool) -> Void)? = nil
    var autocorrect = true

    @FocusState private var internalFocus: Bool
    @State private var uiFocused = false
    @State private var uiFocusRequest = 0
    @State private var prefixIconWidth: CGFloat = 48
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let inputGap: CGFloat = 4

    private var usesUIKitField: Bool { obscureText || obscurable }

    private var isFocused: Bool { usesUIKitField ? uiFocused : (focus?.wrappedValue ?? internalFocus) }

    private var effectiveMinLines: Int { minLines ?? maxLines ?? 1 }

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let isDark = colorScheme == .dark
        let filled = decoration.filled ?? true
        let fill = decoration.fillColor ?? scheme.inputFill
        let dense = decoration.isDense ?? false
        let collapsed = decoration.isCollapsed ?? false
        let padding = decoration.contentPadding ?? (collapsed ? EdgeInsets() : (dense ? EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16) : EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)))
        let inputStyle = TextStyle.bodyLarge.copyWith(color: enabled ? scheme.onSurface : scheme.onSurface.opacity(0.38)).merge(style)
        let hintStyle = inputStyle.merge(TextStyle.inputHint.copyWith(color: scheme.inputHint)).merge(decoration.hintStyle)
        let defaultBorder = InputBorder.outline(radius: 12, color: nil, width: 0)
        let border: InputBorder = {
            if !enabled { return decoration.disabledBorder ?? decoration.border ?? defaultBorder }
            if decoration.errorText != nil {
                if isFocused { return decoration.focusedErrorBorder ?? .outline(radius: 12, color: scheme.error, width: 2) }
                return decoration.errorBorder ?? .outline(radius: 12, color: AppColors.error, width: 1)
            }
            if isFocused {
                return decoration.focusedBorder ?? (decoration.border.map { b -> InputBorder in
                    if case .none = b { return .none }
                    return .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.5)
                } ?? .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.5))
            }
            return decoration.enabledBorder ?? (decoration.border.map { b -> InputBorder in
                if case .none = b { return .none }
                return .outline(radius: 12, color: scheme.inputBorder, width: 1)
            } ?? .outline(radius: 12, color: scheme.inputBorder, width: 1))
        }()

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: maxLines == 1 ? .center : .top, spacing: 0) {
                if let prefixIcon = decoration.prefixIcon {
                    prefixIcon
                        .iconTheme(color: scheme.onSurfaceVariant, size: 24)
                        .frame(minWidth: decoration.prefixIconMinWidth, minHeight: 48)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { prefixIconWidth = $0 }
                    Spacer().frame(width: Self.inputGap)
                } else {
                    Spacer().frame(width: padding.leading + Self.inputGap)
                }
                if let prefix = decoration.prefix {
                    prefix
                }
                if let prefixText = decoration.prefixText {
                    Text(prefixText).style(inputStyle.copyWith(color: scheme.onSurfaceVariant))
                }
                let inSize = inputStyle.fontSize ?? 16
                let hintSize = hintStyle.fontSize ?? 14
                let lineHeight = inSize * (inputStyle.height ?? AppFont.ascentDescentRatio)
                let flatHint = TextStyle(
                    fontSize: hintStyle.fontSize,
                    fontWeight: hintStyle.fontWeight,
                    fontFamily: hintStyle.fontFamily,
                    color: hintStyle.color,
                    letterSpacing: hintStyle.letterSpacing,
                    height: maxLines == 1 ? AppFont.ascentDescentRatio : hintStyle.height,
                    decoration: hintStyle.decoration,
                    italic: hintStyle.italic
                )
                let contentLines = maxLines == 1 ? lineHeight : CGFloat(effectiveMinLines) * lineHeight
                let hasIcon = decoration.prefixIcon != nil || decoration.suffixIcon != nil
                let interactive = (dense || collapsed || hasIcon) ? 0 : max(0, (48 - padding.top - padding.bottom - contentLines) / 2)
                let hintLine = hintSize * (flatHint.height ?? AppFont.fontLineHeight)
                let baselineIn = (lineHeight - inSize * AppFont.fontLineHeight) / 2 + inSize * AppFont.fontAscent
                let baselineHint = (hintLine - hintSize * AppFont.fontLineHeight) / 2 + hintSize * AppFont.fontAscent
                ZStack(alignment: maxLines == 1 ? .leading : .topLeading) {
                    if text.isEmpty, let hint = floatingLabel != nil ? (isFocused ? decoration.hintText : nil) : (decoration.hintText ?? decoration.labelText) {
                        Text(hint)
                            .style(flatHint, lineBox: false)
                            .lineLimit(maxLines == 1 ? 1 : nil)
                            .offset(y: maxLines == 1 ? 0.36377 * (inSize - hintSize) : baselineIn - baselineHint)
                            .allowsHitTesting(false)
                    }
                    field(inputStyle: inputStyle)
                }
                .frame(height: maxLines == 1 ? lineHeight : nil)
                .frame(minHeight: maxLines == 1 ? nil : CGFloat(effectiveMinLines) * lineHeight, alignment: .topLeading)
                .padding(.top, padding.top + interactive)
                .padding(.bottom, padding.bottom + interactive)
                if let suffixText = decoration.suffixText {
                    Text(suffixText).style(inputStyle.copyWith(color: scheme.onSurfaceVariant))
                }
                if let suffixIcon = decoration.suffixIcon {
                    Spacer().frame(width: Self.inputGap)
                    suffixIcon
                        .iconTheme(color: scheme.onSurfaceVariant, size: 24)
                        .frame(minWidth: decoration.suffixIconMinWidth, minHeight: 48)
                } else {
                    Spacer().frame(width: padding.trailing + Self.inputGap)
                }
            }
            .modifier(LabeledBorder(
                floatingLabel: floatingLabel,
                border: border,
                fill: filled ? fill : .clear,
                floating: !text.isEmpty || (isFocused && enabled),
                isFocused: isFocused,
                hasError: decoration.errorText != nil,
                enabled: enabled,
                labelX: decoration.prefixIcon != nil ? prefixIconWidth + Self.inputGap : padding.leading + Self.inputGap,
                floatX: padding.leading + Self.inputGap,
                trailingSpace: decoration.suffixIcon != nil ? Self.inputGap + decoration.suffixIconMinWidth : padding.trailing + Self.inputGap,
                plain: { AnyView(borderBackground(border, fill: filled ? fill : .clear)) }
            ))
            .contentShape(Rectangle())
            .onTapGesture {
                if readOnly { onTap?() } else { setFocus(true); onTap?() }
            }
            if let error = decoration.errorText {
                Text(error)
                    .style(TextStyle.bodySmall.copyWith(color: AppColors.error).merge(decoration.errorStyle))
                    .padding(.horizontal, padding.leading)
                    .padding(.top, 4)
            } else if let helper = decoration.helperText {
                Text(helper)
                    .style(TextStyle.bodySmall.copyWith(color: scheme.onSurfaceVariant))
                    .padding(.horizontal, padding.leading)
                    .padding(.top, 4)
            }
        }
        .opacity(enabled ? 1 : 0.6)
        .onChange(of: focusTrigger) { _, _ in setFocus(true) }
        .onChange(of: isFocused) { _, focused in onFocusChange?(focused) }
        .onAppear {
            if autofocus {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { setFocus(true) }
            }
        }
    }

    private var floatingLabel: String? {
        guard let label = decoration.labelText else { return nil }
        if case .outline = (decoration.enabledBorder ?? decoration.border ?? .outline(radius: 12, color: nil, width: 0)) {
            return label
        }
        return nil
    }

    private func setFocus(_ value: Bool) {
        if usesUIKitField {
            if value { uiFocusRequest += 1 }
            return
        }
        if let focus { focus.wrappedValue = value } else { internalFocus = value }
    }

    @ViewBuilder
    private func field(inputStyle: TextStyle) -> some View {
        let fieldStyle = TextStyle(
            fontSize: inputStyle.fontSize,
            fontWeight: inputStyle.fontWeight,
            fontFamily: inputStyle.fontFamily,
            color: inputStyle.color,
            letterSpacing: inputStyle.letterSpacing,
            height: inputStyle.height,
            decoration: inputStyle.decoration
        )
        let binding = Binding<String>(
            get: { text },
            set: { newValue in
                var value = newValue
                if let maxLength, value.count > maxLength { value = String(value.prefix(maxLength)) }
                text = value
                onChanged?(value)
            }
        )
        if usesUIKitField {
            let size = (fieldStyle.fontSize ?? 16) * AppFont.textScale(dynamicTypeSize)
            let fontName = AppFont.flutterFontName(family: fieldStyle.fontFamily ?? .w400, requested: fieldStyle.fontWeight ?? .w400, size: size)
            SecureCapableField(
                text: binding,
                obscure: obscureText,
                font: UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size),
                color: UIColor(fieldStyle.color ?? .primary),
                tint: UIColor(decoration.errorText != nil ? AppColors.error : (cursorColor ?? AppColors.primary)),
                kern: fieldStyle.letterSpacing ?? 0,
                keyboardType: uiKeyboard,
                contentType: textContentType,
                returnKey: uiReturnKey,
                enabled: enabled && !readOnly,
                focusRequest: uiFocusRequest,
                onFocusChange: { uiFocused = $0 },
                onSubmit: { onSubmitted?(text) }
            )
        } else if let maxLines, maxLines > 1 {
            InputFieldHeightClamp(maxHeight: CGFloat(maxLines) * linePitch(fieldStyle).pitch) {
                standardField(binding: binding, fieldStyle: fieldStyle)
            }
        } else {
            standardField(binding: binding, fieldStyle: fieldStyle)
        }
    }

    private func linePitch(_ fieldStyle: TextStyle) -> (natural: CGFloat, pitch: CGFloat) {
        let size = (fieldStyle.fontSize ?? 16) * AppFont.textScale(dynamicTypeSize)
        let natural = size * AppFont.fontLineHeight
        return (natural, natural + (fieldStyle.height.map { max(0, size * ($0 - AppFont.ascentDescentRatio)) } ?? 0))
    }

    @ViewBuilder
    private func standardField(binding: Binding<String>, fieldStyle: TextStyle) -> some View {
        let metrics = linePitch(fieldStyle)
        Group {
            if maxLines == 1 {
                TextField("", text: binding)
            } else {
                TextField("", text: binding, axis: .vertical)
                    .lineLimit(effectiveMinLines...(maxLines.map { Int((CGFloat($0) * metrics.pitch / metrics.natural - 0.001).rounded(.up)) } ?? 1000))
            }
        }
        .style(fieldStyle, lineBox: false)
        .replaceDefaultTextStyle(TextStyle(fontSize: 16, fontWeight: .w400, fontFamily: .w400, letterSpacing: 0.5))
        .tint(decoration.errorText != nil ? AppColors.error : (cursorColor ?? AppColors.primary))
        .disabled(!enabled || readOnly)
        .multilineTextAlignment(textAlign)
        .keyboardType(uiKeyboard)
        .textContentType(textContentType ?? (keyboardType == .emailAddress ? .emailAddress : nil))
        .textInputAutocapitalization(autocap)
        .autocorrectionDisabled(!autocorrect || keyboardType == .emailAddress || obscureText)
        .submitLabel(submitLabel)
        .onSubmit { onSubmitted?(text) }
        .modifier(FocusBinder(external: focus, fallback: $internalFocus))
    }

    private var uiKeyboard: UIKeyboardType {
        switch keyboardType {
        case .number: return .numberPad
        case .numberWithOptions: return .decimalPad
        case .phone: return .phonePad
        case .emailAddress: return .emailAddress
        case .url: return .URL
        default: return .default
        }
    }

    private var autocap: TextInputAutocapitalization {
        switch textCapitalization {
        case .none: return keyboardType == .text || keyboardType == .multiline ? .never : .never
        case .words: return .words
        case .sentences: return .sentences
        case .characters: return .characters
        }
    }

    private var uiReturnKey: UIReturnKeyType {
        switch textInputAction {
        case .next: return .next
        case .search: return .search
        case .send: return .send
        case .go: return .go
        case .newline: return .default
        case .done: return .done
        case nil: return keyboardType == .multiline || maxLines != 1 ? .default : .done
        }
    }

    private var submitLabel: SubmitLabel {
        switch textInputAction {
        case .next: return .next
        case .search: return .search
        case .send: return .send
        case .go: return .go
        case .newline: return .return
        case .done: return .done
        case nil: return keyboardType == .multiline || maxLines != 1 ? .return : .done
        }
    }

    @ViewBuilder
    private func borderBackground(_ border: InputBorder, fill: Color) -> some View {
        switch border {
        case .none:
            Rectangle().fill(fill)
        case let .outline(radius, color, width):
            RoundedRectangle(cornerRadius: radius)
                .fill(fill)
                .overlay(
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(color ?? .clear, lineWidth: width)
                )
        case let .underline(color, width):
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle().fill(color ?? MaterialScheme.of(colorScheme).onSurfaceVariant).frame(height: width)
            }
            .background(fill)
        }
    }
}

private struct LabeledBorder: ViewModifier {
    let floatingLabel: String?
    let border: InputBorder
    let fill: Color
    let floating: Bool
    let isFocused: Bool
    let hasError: Bool
    let enabled: Bool
    let labelX: CGFloat
    let floatX: CGFloat
    let trailingSpace: CGFloat
    let plain: () -> AnyView

    func body(content: Content) -> some View {
        if let floatingLabel {
            let (radius, color, width): (CGFloat, Color, CGFloat) = {
                switch border {
                case let .outline(radius, color, width): return (radius, color ?? .clear, width)
                default: return (12, .clear, 0)
                }
            }()
            content.modifier(OutlinedFloatingLabel(
                label: floatingLabel,
                floating: floating,
                isFocused: isFocused,
                hasError: hasError,
                enabled: enabled,
                labelX: labelX,
                floatX: floatX,
                trailingSpace: trailingSpace,
                radius: radius,
                fill: fill,
                borderColor: color,
                borderWidth: width
            ))
        } else {
            content.background(plain())
        }
    }
}

private struct InputFieldHeightClamp: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: proposal.height.map { min($0, maxHeight) }))
        return CGSize(width: size.width, height: min(size.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

private struct FocusBinder: ViewModifier {
    let external: FocusState<Bool>.Binding?
    var fallback: FocusState<Bool>.Binding

    func body(content: Content) -> some View {
        if let external {
            content.focused(external)
        } else {
            content.focused(fallback)
        }
    }
}

private struct SecureCapableField: UIViewRepresentable {
    @Binding var text: String
    let obscure: Bool
    let font: UIFont
    let color: UIColor
    let tint: UIColor
    let kern: CGFloat
    let keyboardType: UIKeyboardType
    let contentType: UITextContentType?
    let returnKey: UIReturnKeyType
    let enabled: Bool
    let focusRequest: Int
    let onFocusChange: (Bool) -> Void
    let onSubmit: () -> Void

    func makeUIView(context: Context) -> NonClearingTextField {
        let field = NonClearingTextField()
        field.delegate = context.coordinator
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.backgroundColor = .clear
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: NonClearingTextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        field.font = font
        field.textColor = color
        field.tintColor = tint
        field.defaultTextAttributes[.kern] = kern
        field.keyboardType = keyboardType
        if field.textContentType != contentType { field.textContentType = contentType }
        field.returnKeyType = returnKey
        field.isEnabled = enabled
        if field.isSecureTextEntry != obscure {
            field.setSecure(obscure)
        }
        if context.coordinator.lastFocusRequest != focusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            DispatchQueue.main.async { _ = field.becomeFirstResponder() }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SecureCapableField
        var lastFocusRequest: Int

        init(parent: SecureCapableField) {
            self.parent = parent
            self.lastFocusRequest = parent.focusRequest
        }

        @objc func changed(_ field: UITextField) {
            let value = field.text ?? ""
            if parent.text != value { parent.text = value }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.onFocusChange(true)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.onFocusChange(false)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onSubmit()
            textField.resignFirstResponder()
            return false
        }
    }
}

private final class NonClearingTextField: UITextField {
    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became && isSecureTextEntry, let current = text, !current.isEmpty {
            text = ""
            insertText(current)
        }
        return became
    }

    func setSecure(_ secure: Bool) {
        let current = text
        let wasEditing = isFirstResponder
        isSecureTextEntry = secure
        text = nil
        if wasEditing, secure, let current {
            insertText(current)
        } else {
            text = current
        }
    }
}
