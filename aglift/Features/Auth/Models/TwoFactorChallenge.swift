import Foundation

enum TwoFactorMethod: String, CaseIterable {
    case totp = "totp"
    case email = "email"
    case recoveryCode = "recovery_code"

    var apiValue: String { rawValue }

    var isNumericCode: Bool { self != .recoveryCode }

    static let numericCodeLength = 6

    static func fromApi(_ value: Any?) -> TwoFactorMethod? {
        guard let value = value as? String else { return nil }
        return TwoFactorMethod(rawValue: value)
    }
}

struct TwoFactorChallenge: Equatable {
    let token: String
    let methods: [TwoFactorMethod]
    let emailSent: Bool
    let expiresAt: DateTime

    static let defaultLifetime = Duration(minutes: 10)
    private static let maxLifetimeSeconds = Int(Int64.max / 1_000_000)

    static func fromJson(_ data: JSON, now: DateTime? = nil) -> TwoFactorChallenge? {
        guard let token = JsonParser.toStr(data["challenge_token"]), !token.isEmpty else { return nil }

        var methods: [TwoFactorMethod] = []
        if let raw = data["methods"] as? [Any] {
            for value in raw {
                if let method = TwoFactorMethod.fromApi(value), !methods.contains(method) { methods.append(method) }
            }
        }
        if methods.isEmpty { return nil }

        return TwoFactorChallenge(
            token: token,
            methods: methods,
            emailSent: JsonParser.toBool(data["email_sent"]) ?? false,
            expiresAt: expiry(JsonParser.toInt(data["expires_in"]), now)
        )
    }

    static func isChallengeResponse(_ json: JSON) -> Bool {
        if let meta = json["meta"] as? JSON, (meta["next_action"] as? String) == "two_factor" { return true }
        guard let data = json["data"] as? JSON else { return false }
        return !JsonParser.isNull(data["challenge_token"])
    }

    var primaryMethod: TwoFactorMethod { methods[0] }

    func isExpiredAt(_ now: DateTime) -> Bool { !now.isBefore(expiresAt) }

    func afterResend(_ expiresIn: Int?, now: DateTime? = nil) -> TwoFactorChallenge {
        TwoFactorChallenge(token: token, methods: methods, emailSent: true, expiresAt: Self.expiry(expiresIn, now))
    }

    private static func expiry(_ seconds: Int?, _ now: DateTime?) -> DateTime {
        let lifetime = seconds.flatMap { $0 > 0 ? Duration(seconds: min($0, maxLifetimeSeconds)) : nil } ?? defaultLifetime
        return (now ?? DateTime.now()).add(lifetime)
    }
}
