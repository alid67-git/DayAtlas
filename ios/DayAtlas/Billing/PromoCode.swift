import Foundation

/// Hardcoded promo unlock (mirrors Android PromoCode.kt).
enum PromoCode {
    private static let code = "DAYATLASDOST"
    private static let unlockDays: Int64 = 30

    static func redeem(_ input: String, prefs: AppPrefs = .shared) -> Bool {
        guard input.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(code) == .orderedSame else {
            return false
        }
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        prefs.promoUnlockExpiresAtMillis = now + unlockDays * 24 * 60 * 60 * 1000
        return true
    }

    static func isActive(prefs: AppPrefs = .shared) -> Bool {
        prefs.promoUnlocked
    }
}
