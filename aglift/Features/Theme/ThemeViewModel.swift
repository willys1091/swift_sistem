import SwiftUI
import Observation

enum AppThemeMode: String {
    case system, light, dark
}

@Observable
final class ThemeViewModel {
    private static let keyOverride = "theme_override"

    private let storage: StorageService
    private(set) var mode: AppThemeMode = .light
    private var hasLocalOverride = false

    var isDark: Bool {
        mode == .dark || (mode == .system && UIScreen.main.traitCollection.userInterfaceStyle == .dark)
    }

    var colorScheme: ColorScheme? {
        switch mode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    init(storage: StorageService) {
        self.storage = storage
        restore()
    }

    private func restore() {
        if let saved = storage.getString(Self.keyOverride) {
            hasLocalOverride = true
            mode = AppThemeMode(rawValue: saved) ?? .light
        }
        applyToWindows()
    }

    func applyFromApi(_ prefersDark: Bool) {
        if hasLocalOverride { return }
        let next: AppThemeMode = prefersDark ? .dark : .light
        if mode == next { return }
        mode = next
        applyToWindows()
    }

    func setMode(_ next: AppThemeMode) {
        if hasLocalOverride && mode == next { return }
        mode = next
        hasLocalOverride = true
        storage.setString(Self.keyOverride, next.rawValue)
        applyToWindows()
    }

    func toggle() {
        setMode(isDark ? .light : .dark)
    }

    func applyToWindows() {
        let style: UIUserInterfaceStyle
        switch mode {
        case .system: style = .unspecified
        case .light: style = .light
        case .dark: style = .dark
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}
