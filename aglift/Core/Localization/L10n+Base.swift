import Foundation

extension L10n {
    static func t(_ en: String, _ id: String) -> String {
        LocaleViewModel.shared.languageCode == "en" ? en : id
    }

    static var languageCode: String {
        LocaleViewModel.shared.languageCode
    }

    static var localeIdentifier: String {
        languageCode == "id" ? "id_ID" : "en_US"
    }
}
