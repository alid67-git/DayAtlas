import Foundation

enum AppLocale {
    static let system = ""
    static let supported = ["tr", "en", "de", "zh", "hi", "es", "fr", "ar"]

    static func normalize(_ tag: String?) -> String {
        guard let tag, supported.contains(tag) else { return system }
        return tag
    }

    static func applyFromPrefs() {
        apply(AppPrefs.shared.appLanguage)
    }

    static func apply(_ tag: String) {
        if tag.isEmpty {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([tag], forKey: "AppleLanguages")
        }
        // Force bundle to pick up language on next L10n lookup via override bundle.
        L10n.resetBundle()
    }

    static var displayNames: [(tag: String, title: String)] {
        [
            ("", L10n.t("lang_system")),
            ("tr", "Türkçe"),
            ("en", "English"),
            ("de", "Deutsch"),
            ("zh", "中文"),
            ("hi", "हिन्दी"),
            ("es", "Español"),
            ("fr", "Français"),
            ("ar", "العربية"),
        ]
    }
}
