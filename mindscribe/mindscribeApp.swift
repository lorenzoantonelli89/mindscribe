//
//  mindscribeApp.swift
//  mindscribe
//
//  Created by Lorenzo_Antonelli on 21/09/25.
//

import SwiftUI

@main
struct mindscribeApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: createViewModel())
                .environmentObject(appState)
                .onAppear {
                    setupApplication()
                }
                .preferredColorScheme(appState.preferredColorScheme)
        }
    }

    private func setupApplication() {
        loadSavedLanguage()
        configureSystemPreferences()

        #if DEBUG
        print("🚀 Mindscribe App launched successfully")
        print("📱 iOS Version: \(UIDevice.current.systemVersion)")
        print("🌍 Current Language: \(appState.currentLanguage.displayName)")
        #endif
    }

    private func loadSavedLanguage() {
        if let savedLanguage = UserDefaults.standard.string(forKey: "selected_language"),
           let language = SupportedLanguage(rawValue: savedLanguage) {
            appState.currentLanguage = language
        }
    }

    private func configureSystemPreferences() {
        // System preferences setup
    }

    private func createViewModel() -> TextProcessorViewModel {
        if #available(iOS 26.0, *) {
            return TextProcessorViewModel(localizationManager: appState.localizationManager)
        } else {
            fatalError("This app requires iOS 26.0 or later for Foundation Models support")
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var currentLanguage: SupportedLanguage {
        didSet {
            saveLanguagePreference()
            localizationManager.currentLanguage = currentLanguage
        }
    }

    @Published var preferredColorScheme: ColorScheme? = nil
    @Published var isFirstLaunch: Bool
    @Published var localizationManager = LocalizationManager()

    private let userDefaults = UserDefaults.standard
    private let firstLaunchKey = "is_first_launch"
    private let languageKey = "selected_language"
    private let colorSchemeKey = "preferred_color_scheme"

    init() {
        if let savedLanguage = userDefaults.string(forKey: languageKey),
           let language = SupportedLanguage(rawValue: savedLanguage) {
            self.currentLanguage = language
        } else {
            if Locale.current.language.languageCode?.identifier == "en" {
                self.currentLanguage = .english
            } else {
                self.currentLanguage = .italian
            }
        }

        self.isFirstLaunch = !userDefaults.bool(forKey: firstLaunchKey)
        loadColorSchemePreference()

        if isFirstLaunch {
            userDefaults.set(true, forKey: firstLaunchKey)
        }

        // Imposta la lingua nel localization manager
        localizationManager.currentLanguage = currentLanguage
    }

    func changeLanguage(to language: SupportedLanguage) {
        print("🌍 DEBUG: AppState changing language to \(language.displayName)")
        currentLanguage = language
        print("✅ DEBUG: AppState language changed")
    }

    func changeColorScheme(to colorScheme: ColorScheme?) {
        print("🌙 DEBUG: AppState changing color scheme to \(String(describing: colorScheme))")
        preferredColorScheme = colorScheme
        saveColorSchemePreference()
        print("✅ DEBUG: AppState color scheme changed and saved")
    }

    func resetUserPreferences() {
        userDefaults.removeObject(forKey: languageKey)
        userDefaults.removeObject(forKey: colorSchemeKey)
        currentLanguage = .italian
        preferredColorScheme = nil
    }

    private func saveLanguagePreference() {
        userDefaults.set(currentLanguage.rawValue, forKey: languageKey)
    }

    private func loadColorSchemePreference() {
        if let savedScheme = userDefaults.string(forKey: colorSchemeKey) {
            switch savedScheme {
            case "light":
                preferredColorScheme = .light
            case "dark":
                preferredColorScheme = .dark
            default:
                preferredColorScheme = nil
            }
        }
    }

    private func saveColorSchemePreference() {
        if let scheme = preferredColorScheme {
            let schemeString = scheme == .light ? "light" : "dark"
            userDefaults.set(schemeString, forKey: colorSchemeKey)
        } else {
            userDefaults.removeObject(forKey: colorSchemeKey)
        }
    }
}