import Foundation

enum AppLanguage: String {
    case system, korean = "ko", english = "en"

    static let preferenceKey = "afterfield.language"

    private static var selected: AppLanguage {
        UserDefaults.standard.string(forKey: preferenceKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    private var languageCode: String {
        switch self {
        case .system:
            let preferred = Bundle.main.preferredLocalizations.first ?? Locale.preferredLanguages.first
            return preferred?.hasPrefix("ko") == true ? "ko" : "en"
        case .korean, .english:
            return rawValue
        }
    }

    var locale: Locale { Locale(identifier: languageCode) }

    private static let bundles: [String: Bundle] = {
        ["en", "ko"].reduce(into: [:]) { bundles, code in
            if let path = Bundle.main.path(forResource: code, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                bundles[code] = bundle
            }
        }
    }()

    static func text(_ key: String) -> String {
        bundles[selected.languageCode]?.localizedString(forKey: key, value: key, table: nil) ?? key
    }

    static func formatted(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: selected.locale, arguments: arguments)
    }
}
