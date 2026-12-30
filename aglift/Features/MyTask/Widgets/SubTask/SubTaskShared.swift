import SwiftUI

struct SubTaskMiniAvatar: View {
    let name: String
    var size: CGFloat = 22

    var body: some View {
        Text(name.isEmpty ? "?" : String(name.prefix(1)).uppercased())
            .style(TextStyle(fontSize: size * 0.4, fontWeight: .w700, color: .white))
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: [AppColors.primaryLight, AppColors.primaryDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }
}

struct SubTaskDateCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let value: DateTime?
    let displayFmt: DateFormat
    let isDark: Bool
    let onTap: () -> Void
    var onClear: (() -> Void)? = nil

    var body: some View {
        let hasValue = value != nil
        let cardColor = isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100

        HStack(spacing: 0) {
            Icon(
                Icons.calendar_today_rounded,
                size: 13,
                color: hasValue ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppColors.textDisabled
            )
            Spacer().frame(width: 6)
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w600,
                        color: hasValue ? AppGlass.of(colorScheme).chipInk(AppColors.primary) : AppGlass.of(colorScheme).ink2
                    ))
                Spacer().frame(height: 2)
                Text(hasValue ? displayFmt.format(value!) : L10n.subTaskPickDate)
                    .style(TextStyle(
                        fontSize: AppFontSize.small,
                        fontWeight: hasValue ? .w600 : .w400,
                        color: hasValue
                            ? (isDark ? .white : AppColors.textPrimary)
                            : AppColors.textDisabled
                    ))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onClear {
                Icon(Icons.close_rounded, size: 14, color: AppColors.textDisabled)
                    .tapZone(AppTouch.min) { onClear() }
            }
        }
        .padding(.symmetric(horizontal: 12, vertical: 10))
        .padding(1)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(hasValue ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.06) : cardColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    hasValue
                        ? AppColors.primary.withValues(alpha: 0.4)
                        : AppGlass.of(colorScheme).sep,
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .pressable { onTap() }
    }
}

func subTaskShowError(_ provider: MyTaskViewModel, _ fallback: String) {
    ScaffoldMessenger.shared.showSnackBar(SnackBar(
        backgroundColor: AppColors.errorStrong,
        behavior: .floating
    ) {
        Text(provider.actionError ?? fallback).style(nil)
    })
}

func subTaskToggleFromTile(_ provider: MyTaskViewModel, _ taskId: Int, _ subTask: SubTaskModel) async {
    let fallback = L10n.generalError
    let ok = await provider.toggleSubTask(taskId, subTask.id, subTask.isComplete)
    if !ok { subTaskShowError(provider, fallback) }
}

func subTaskShowChildrenHint() {
    Fluttertoast.showToast(
        msg: L10n.subTaskFinishChildrenFirst,
        timeInSecForIosWeb: 2
    )
}

extension View {
    @ViewBuilder
    func subTaskOnTap(_ action: (() -> Void)?, haptic: AppHaptic? = nil) -> some View {
        if let action {
            contentShape(Rectangle()).pressable(haptic: haptic, action: action)
        } else {
            self
        }
    }
}
