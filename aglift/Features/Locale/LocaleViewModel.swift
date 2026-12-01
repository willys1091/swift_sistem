import Foundation
import Observation

@Observable
final class LocaleViewModel {
    static let shared = LocaleViewModel()

    private static let key = "app_locale"
    private let prefs = PrefixedDefaults(prefix: StorageService.keyPrefix)

    private(set) var locale: String?

    @ObservationIgnored private var listeners: [() -> Void] = []

    var isSystemDefault: Bool { locale == nil }

    var languageCode: String {
        locale ?? Self.deviceLanguage
    }

    private static let deviceLanguage: String = {
        for tag in Locale.preferredLanguages {
            if let code = Locale(identifier: tag).language.languageCode?.identifier, code == "id" || code == "en" {
                return code
            }
        }
        return "id"
    }()

    private init() {
        locale = prefs.string(forKey: Self.key)
    }

    func addListener(_ listener: @escaping () -> Void) {
        listeners.append(listener)
    }

    func setLocale(_ code: String) {
        locale = code
        prefs.set(code, forKey: Self.key)
        listeners.forEach { $0() }
    }

    func clearLocale() {
        locale = nil
        prefs.removeObject(forKey: Self.key)
        listeners.forEach { $0() }
    }
}
