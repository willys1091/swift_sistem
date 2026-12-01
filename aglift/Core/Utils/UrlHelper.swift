import UIKit

enum UrlHelper {
    static func openUrl(_ url: String) async {
        guard let uri = URL(string: url), UIApplication.shared.canOpenURL(uri) else { return }
        await UIApplication.shared.open(uri)
    }

    static func openPhone(_ phone: String) async {
        guard let uri = URL(string: "tel:\(phone)"), UIApplication.shared.canOpenURL(uri) else { return }
        await UIApplication.shared.open(uri)
    }

    static func openWhatsApp(_ phone: String, message: String? = nil) async {
        let text = message?.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")) ?? ""
        let cleaned = phone.replacingOccurrences(of: #"[\s\-+]"#, with: "", options: .regularExpression)
        let number = cleaned.hasPrefix("0") ? "62" + cleaned.dropFirst() : cleaned
        guard let uri = URL(string: "https://wa.me/\(number)?text=\(text)"), UIApplication.shared.canOpenURL(uri) else { return }
        await UIApplication.shared.open(uri)
    }

    static func launchUrl(_ url: URL) async -> Bool {
        await UIApplication.shared.open(url)
    }

    static func canLaunchUrl(_ url: URL) -> Bool {
        UIApplication.shared.canOpenURL(url)
    }
}
