import SwiftUI

struct TaskNoteInput: View {
    @Binding var text: String
    let isSubmitting: Bool
    let isDark: Bool
    let onSubmit: () -> Void
    let onCancel: () -> Void

    @FocusState private var focused: Bool
    @Environment(\.safeBottom) private var safeBottom
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GlassSurface(
            padding: .fromLTRB(2, 10, 12, 12 + safeBottom),
            borderRadius: .zero,
            fill: AppGlass.of(colorScheme).sheet,
            blur: 24,
            elevated: false
        ) {
            HStack(alignment: .bottom, spacing: 0) {
                IconButtonView(
                    icon: Icons.close_rounded,
                    size: 20,
                    color: AppGlass.of(colorScheme).ink2,
                    padding: 0,
                    onPressed: onCancel
                )
                TaskInputTextBox(
                    text: $text,
                    focus: $focused,
                    hintText: L10n.taskWriteNote,
                    isDark: isDark,
                    maxHeight: 100 - 2
                )
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isDark ? AppColors.teal.withValues(alpha: 0.08) : AppColors.teal.withValues(alpha: 0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(AppColors.teal.withValues(alpha: 0.3), lineWidth: 1)
                )
                .frame(maxWidth: .infinity)
                Spacer().frame(width: 8)
                TaskInputSendButton(
                    color: AppColors.teal,
                    icon: Icons.sticky_note_2_rounded,
                    isSubmitting: isSubmitting,
                    onSubmit: onSubmit
                )
            }
        }
    }
}

struct TaskCommentInput: View {
    @Binding var text: String
    var focusNode: FocusState<Bool>.Binding
    let isSubmitting: Bool
    let isDark: Bool
    let onSubmit: () -> Void
    let onCancel: () -> Void
    @Environment(\.safeBottom) private var safeBottom
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GlassSurface(
            padding: .fromLTRB(2, 10, 12, 12 + safeBottom),
            borderRadius: .zero,
            fill: AppGlass.of(colorScheme).sheet,
            blur: 24,
            elevated: false
        ) {
            HStack(alignment: .bottom, spacing: 0) {
                IconButtonView(
                    icon: Icons.close_rounded,
                    size: 20,
                    color: AppGlass.of(colorScheme).ink2,
                    padding: 0,
                    onPressed: onCancel
                )
                TaskInputTextBox(
                    text: $text,
                    focus: focusNode,
                    hintText: L10n.taskWriteComment,
                    isDark: isDark,
                    maxHeight: 100
                )
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100)
                )
                .frame(maxWidth: .infinity)
                Spacer().frame(width: 8)
                TaskInputSendButton(
                    color: AppColors.primary,
                    icon: Icons.send_rounded,
                    isSubmitting: isSubmitting,
                    onSubmit: onSubmit
                )
            }
        }
    }
}

private struct TaskInputTextBox: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var text: String
    var focus: FocusState<Bool>.Binding
    let hintText: String
    let isDark: Bool
    let maxHeight: CGFloat

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let focused = focus.wrappedValue
        TaskMaxHeightBox(maxHeight: maxHeight) {
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                    filled: false,
                    contentPadding: .symmetric(horizontal: 12, vertical: 10),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none
                ),
                style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? Color.white : AppColors.textPrimary
                ),
                textInputAction: .newline,
                maxLines: 4,
                minLines: 1,
                focus: focus
            )
            .frame(minHeight: 48)
            .contentShape(Rectangle())
            .onTapGesture { focus.wrappedValue = true }
        }
        .clipped()
        .background(RoundedRectangle(cornerRadius: 12).fill(scheme.inputFill))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    focused ? (isDark ? AppColors.primaryLight : AppColors.primary) : scheme.inputBorder,
                    lineWidth: focused ? 1.5 : 1
                )
        )
        .animation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.167), value: focused)
    }
}

private struct TaskInputSendButton: View {
    let color: Color
    let icon: IconData
    let isSubmitting: Bool
    let onSubmit: () -> Void

    var body: some View {
        ZStack {
            if isSubmitting {
                CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 20)
            } else {
                Icon(icon, size: 18, color: Colors.white)
            }
        }
        .frame(width: 40, height: 40)
        .background(
            Circle()
                .fill(color)
                .boxShadow(color: color.withValues(alpha: 0.4), blurRadius: 8, offset: .offset(0, 3))
        )
        .contentShape(Circle())
        .pressable(enabled: !isSubmitting) { onSubmit() }
    }
}

private struct TaskMaxHeightBox: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let size = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: min(size.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}
