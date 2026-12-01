import SwiftUI

struct CustomAlertDialog: View {
    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let message: String
    var confirmLabel: String? = nil
    var cancelLabel: String? = nil
    var confirmColor: Color? = nil
    let onConfirm: () -> Void
    var onCancel: (() -> Void)? = nil

    var body: some View {
        AlertDialogView(radius: 20) {
            Text(title).style(TextStyle(fontWeight: .w600))
        } content: {
            Text(message).style(color: AppGlass.of(colorScheme).ink2)
        } actions: {
            if let cancelLabel {
                CustomButton(label: cancelLabel, onPressed: { onCancel?() ?? modal?.pop() }, isOutlined: true)
            }
            Color.clear.frame(width: 0, height: 8)
            CustomButton(label: confirmLabel ?? L10n.confirm, onPressed: onConfirm, color: confirmColor)
        }
    }

    static func show(
        title: String,
        message: String,
        confirmLabel: String? = nil,
        cancelLabel: String? = nil,
        confirmColor: Color? = nil
    ) async -> Bool? {
        await Presenter.showDialog {
            CustomAlertDialogHosted(title: title, message: message, confirmLabel: confirmLabel, cancelLabel: cancelLabel ?? L10n.cancel, confirmColor: confirmColor)
        } as? Bool
    }
}

private struct CustomAlertDialogHosted: View {
    @Environment(\.modal) private var modal
    let title: String
    let message: String
    let confirmLabel: String?
    let cancelLabel: String
    let confirmColor: Color?

    var body: some View {
        CustomAlertDialog(
            title: title,
            message: message,
            confirmLabel: confirmLabel,
            cancelLabel: cancelLabel,
            confirmColor: confirmColor,
            onConfirm: { modal?.pop(true) },
            onCancel: { modal?.pop(false) }
        )
    }
}
