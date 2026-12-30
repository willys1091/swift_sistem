import SwiftUI

struct EditActivitySheet: View {
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    let item: ActivityItem
    let taskId: Int
    let provider: MyTaskViewModel
    let isDark: Bool

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme

    @State private var text: String
    @State private var isSaving = false
    @FocusState private var focused: Bool

    init(item: ActivityItem, taskId: Int, provider: MyTaskViewModel, isDark: Bool) {
        self.item = item
        self.taskId = taskId
        self.provider = provider
        self.isDark = isDark
        _text = State(initialValue: htmlToPlainText(item.content))
    }

    private var mounted: Bool { modal?.isShown ?? true }

    private func save() async {
        let edited = self.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = edited.isEmpty ? edited : editedHtml(item.content, edited)
        if text.isEmpty { return }
        isSaving = true

        let ok: Bool
        if item.isComment {
            ok = await provider.updateComment(taskId, item.id, text)
        } else {
            ok = await provider.updateNote(taskId, item.id, text)
        }

        if !mounted { return }
        if ok {
            modal?.pop()
        } else {
            isSaving = false
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating,
                margin: EdgeInsets(top: 5, leading: 15, bottom: 10, trailing: 15), // luar-skala: margin bawaan SnackBar mengambang Material
                radius: 4
            ) {
                Text(provider.actionError ??
                    (item.isComment ? L10n.taskCommentUpdateFailed : L10n.taskNoteUpdateFailed)).style(nil)
            })
        }
    }

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let sheetBg = AppGlass.of(colorScheme).sheet
        let title = item.isComment ? L10n.taskEditComment : L10n.taskEditNote

        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Color.white.withValues(alpha: 0.15) : Color.black.withValues(alpha: 0.10))
                .frame(width: 36, height: 4)
                .padding(.only(bottom: 16))
                .frame(maxWidth: .infinity, alignment: .center)
            Text(title)
                .style(TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: .w700,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ))
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 14)
            InputField(
                text: $text,
                decoration: InputDecoration(
                    hintText: item.isComment ? L10n.taskWriteComment : L10n.taskWriteNote,
                    hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                    contentPadding: .symmetric(horizontal: 12, vertical: 10),
                    border: InputBorder.none,
                    enabledBorder: .outline(radius: 12, color: scheme.inputBorder, width: 1),
                    focusedBorder: .outline(radius: 12, color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.5)
                ),
                style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: isDark ? Colors.white : AppColors.textPrimary
                ),
                maxLines: 8,
                minLines: 3,
                autofocus: true,
                focus: $focused
            )
            .padding(1)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isDark ? Color.white.withValues(alpha: 0.05) : AppColors.grey100)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(AppGlass.of(colorScheme).sep, lineWidth: 1)
            )
            Spacer().frame(height: 16)
            HStack(alignment: .center, spacing: 0) {
                EditActivityOutlinedButton(
                    borderColor: isDark ? Color.white.withValues(alpha: 0.15) : AppColors.grey300,
                    onPressed: isSaving ? nil : { modal?.pop() }
                ) {
                    Text(L10n.cancel)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            color: isDark ? Colors.white70 : AppColors.textSecondary
                        ))
                }
                .frame(maxWidth: .infinity)
                Spacer().frame(width: 12)
                ElevatedButtonView(
                    backgroundColor: AppColors.primary,
                    radius: 10,
                    padding: .symmetric(vertical: 12),
                    elevation: 0,
                    onPressed: isSaving ? nil : { Task { await save() } }
                ) {
                    if isSaving {
                        CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 18)
                            .frame(width: 18, height: 18)
                    } else {
                        Text(L10n.save)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                fontWeight: .w600,
                                color: Colors.white
                            ))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.fromLTRB(16, 12, 16, 24 + safeBottom))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                .fill(sheetBg)
        )
        .padding(.bottom, viewInsetsBottom)
    }
}

private struct EditActivityOutlinedButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let borderColor: Color
    var onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: enabled ? scheme.primary : Color(hex: 0x611D1B20)))
                .padding(.symmetric(vertical: 12))
                .frame(maxWidth: .infinity, minHeight: 40)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: scheme.primary, radius: 10))
        .disabled(!enabled)
    }
}
