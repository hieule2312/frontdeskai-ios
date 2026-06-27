import Foundation
import SwiftUI

class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    
    @Published var currentLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(currentLanguage.rawValue, forKey: languageKey)
            bundle = Self.bundle(for: currentLanguage)
        }
    }
    
    private(set) var bundle: Bundle
    private let languageKey = "lamynee_app_language"
    
    enum AppLanguage: String, CaseIterable, Identifiable {
        case english = "en"
        case german = "de"
        case vietnamese = "vi"
        
        var id: String { rawValue }
        
        var displayName: String {
            switch self {
            case .english: return "English"
            case .german: return "Deutsch"
            case .vietnamese: return "Tiếng Việt"
            }
        }
        
        var flag: String {
            switch self {
            case .english: return "🇬🇧"
            case .german: return "🇩🇪"
            case .vietnamese: return "🇻🇳"
            }
        }
    }
    
    private init() {
        let saved = UserDefaults.standard.string(forKey: languageKey) ?? "en"
        let language = AppLanguage(rawValue: saved) ?? .english
        self.currentLanguage = language
        self.bundle = Self.bundle(for: language)
    }
    
    private static func bundle(for language: AppLanguage) -> Bundle {
        guard let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return Bundle.main
        }
        return bundle
    }
    
    func localizedString(_ key: String) -> String {
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}

// MARK: - SwiftUI Helper

extension String {
    var localized: String {
        return LocalizationManager.shared.localizedString(self)
    }
}
