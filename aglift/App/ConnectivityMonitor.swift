import Foundation
import Network
import SwiftUI

final class ConnectivityMonitor {
    static let shared = ConnectivityMonitor()

    private let monitor = NWPathMonitor()
    private var isOffline = false
    private var canShowSnackbar = false
    private var started = false

    private init() {}

    func start() {
        guard !started else { return }
        started = true
        isOffline = monitor.currentPath.status != .satisfied
        monitor.pathUpdateHandler = { [weak self] path in
            let offline = path.status != .satisfied
            DispatchQueue.main.async { self?.onChanged(offline) }
        }
        monitor.start(queue: DispatchQueue(label: "connectivity"))
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            self?.canShowSnackbar = true
        }
    }

    private func onChanged(_ offline: Bool) {
        if offline == isOffline { return }
        isOffline = offline
        if !canShowSnackbar { return }
        ScaffoldMessenger.shared.clearSnackBars()
        ScaffoldMessenger.shared.showSnackBar(SnackBar(backgroundColor: offline ? AppColors.errorStrong : AppColors.successStrong, duration: offline ? 10 : 3) {
            HStack(spacing: 12) {
                Icon(offline ? Icons.wifi_off_rounded : Icons.wifi_rounded, size: 20, color: .white)
                Text(offline ? L10n.noInternetSnackbar : L10n.internetRestored)
                    .style(nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        })
    }
}
