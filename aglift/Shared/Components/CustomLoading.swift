import SwiftUI

struct CustomLoading: View {
    var message: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            CircularProgressIndicator(color: AppColors.primary)
            if let message {
                Spacer().frame(height: 16)
                Text(message).style(color: AppColors.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static var loadingTask: Task<Any?, Never>?
    private static weak var loadingModal: ModalController?

    static func show() {
        loadingTask = Task {
            await Presenter.showDialog(barrierDismissible: false) {
                LoadingDialogBody()
            }
        }
    }

    static func hide() {
        LoadingDialogBody.current?.pop()
    }
}

private struct LoadingDialogBody: View {
    static weak var current: ModalController?
    @Environment(\.modal) private var modal

    var body: some View {
        CustomLoading()
            .onAppear { LoadingDialogBody.current = modal }
    }
}
