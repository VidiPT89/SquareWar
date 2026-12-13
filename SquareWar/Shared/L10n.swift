//
//  L10n.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Resolves strings in the language chosen in Settings, for text drawn outside the SwiftUI
/// environment (HUD feeds, kill feed, sounds of the radio) and for formatted strings.
enum L10n {
    private static var cachedBundle: Bundle?
    private static var cachedCode = ""
    private static var cachedLocale = Locale.current

    static var languageCode: String {
        UserDefaults.standard.string(forKey: SettingsKey.language) ?? AppLanguage.systemDefault.rawValue
    }

    static var bundle: Bundle {
        let code = languageCode
        if code == cachedCode, let cachedBundle { return cachedBundle }
        let resolved = Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        cachedBundle = resolved
        cachedLocale = Locale(identifier: code)
        cachedCode = code
        return resolved
    }

    static func string(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        // The bundle lookup refreshes the locale when the language changes; the HUD formats text many times a second.
        let format = string(key)
        return String(format: format, locale: cachedLocale, arguments: arguments)
    }
}
