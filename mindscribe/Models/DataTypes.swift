//
//  DataTypes.swift
//  mindscribe
//
//  Created by Lorenzo_Antonelli on 21/09/25.
//

import Foundation

enum ProcessingState: Equatable {
    case idle
    case processing
    case success(String)
    case error(String)
}

enum TextProcessingAction: String, CaseIterable, Identifiable {
    case mailFormatting = "mail_formatting"
    case toneChange = "tone_change"
    case textSummary = "text_summary"
    case createNotes = "create_notes"

    var id: String { self.rawValue }

    func localizedTitle(localizationManager: LocalizationManager) -> String {
        switch self {
        case .mailFormatting:
            return localizationManager.localizedString("action.mail_formatting", comment: "Formattazione Mail")
        case .toneChange:
            return localizationManager.localizedString("action.tone_change", comment: "Cambio Tono")
        case .textSummary:
            return localizationManager.localizedString("action.text_summary", comment: "Riassunto Testo")
        case .createNotes:
            return localizationManager.localizedString("action.create_notes", comment: "Creazione Appunti")
        }
    }

    func getPrompt(for text: String, customTone: String? = nil) -> String {
        switch self {
        case .mailFormatting:
            return generateMailFormattingPrompt(for: text)

        case .toneChange:
            let tone = customTone ?? "formale"
            return generateToneChangePrompt(for: text, tone: tone)

        case .textSummary:
            return generateSummaryPrompt(for: text)

        case .createNotes:
            return generateKeyPointsPrompt(for: text)
        }
    }
    
    // MARK: - Enhanced Prompt Generators
    
    private func generateMailFormattingPrompt(for text: String) -> String {
        return """
        [TASK=FORMATTAZIONE_EMAIL]
        
        Trasforma il seguente testo in una bozza di email professionale.
        
        REGOLE:
        - Aggiungi un oggetto appropriato e conciso
        - Struttura con saluto, corpo principale e chiusura formale
        - Mantieni il contenuto originale senza aggiunte
        - Usa registro professionale e formale
        - Nessuna emoji o espressioni colloquiali
        
        TESTO ORIGINALE:
        \(text)
        """
    }
    
    private func generateToneChangePrompt(for text: String, tone: String) -> String {
        let toneRules = getToneRules(for: tone)
        
        return """
        [TASK=CAMBIO_TONO]
        
        Modifica il tono del seguente testo rendendolo \(tone).
        
        REGOLE DI TONO:
        \(toneRules)
        
        REGOLE GENERALI:
        - Mantieni il significato originale
        - Non aggiungere informazioni non presenti
        - Mantieni la lingua originale
        - Coerenza completa nel registro linguistico
        
        TESTO ORIGINALE:
        \(text)
        """
    }
    
    private func generateSummaryPrompt(for text: String) -> String {
        let wordCount = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.count
        let targetWords = max(20, min(200, Int(Double(wordCount) * 0.15)))
        
        return """
        [TASK=RIASSUNTO]
        
        Crea un riassunto conciso del seguente testo.
        
        REGOLE:
        - Obiettivo: ~\(targetWords) parole (±10%)
        - Mantieni solo informazioni presenti nel testo
        - Un paragrafo fluido e ben strutturato
        - Non aggiungere conclusioni generiche
        - Mantieni la lingua originale
        
        TESTO ORIGINALE:
        \(text)
        """
    }
    
    private func generateKeyPointsPrompt(for text: String) -> String {
        return """
        [TASK=PUNTI_CHIAVE]
        
        Estrai i punti chiave dal testo seguente.
        
        REGOLE:
        - 4-8 bullet points
        - Formato: "• **Categoria**: contenuto"
        - Categorie disponibili: Diffusione, Benefici, Criticità, Azioni
        - Usa solo categorie realmente presenti nel testo
        - Non aggiungere informazioni non presenti
        - Mantieni la lingua originale
        
        TESTO ORIGINALE:
        \(text)
        """
    }
    
    private func getToneRules(for tone: String) -> String {
        switch tone.lowercased() {
        case "formale", "professionale":
            return """
            - Registro formale e distaccato
            - Usa "Lei" e forme di cortesia
            - Nessuna emoji o espressioni colloquiali
            - Struttura professionale
            """
        case "informale":
            return """
            - Registro colloquiale e diretto
            - Usa "tu" e forme informali
            - Può includere emoji appropriate
            - Linguaggio naturale e spontaneo
            """
        case "amichevole":
            return """
            - Tono cordiale e accogliente
            - Usa "tu" e forme amichevoli
            - Può includere emoji positive
            - Espressioni calorose e positive
            """
        case "entusiasta":
            return """
            - Tono energico e motivante
            - Usa esclamazioni appropriate
            - Linguaggio dinamico e coinvolgente
            - Esprime entusiasmo genuino
            """
        case "calmo":
            return """
            - Tono rilassato e pacato
            - Evita esclamazioni eccessive
            - Linguaggio tranquillo e rassicurante
            - Promuove serenità e calma
            """
        default:
            return """
            - Mantieni il tono originale
            - Non modificare il registro linguistico
            - Conserva lo stile del testo
            """
        }
    }
}

enum ToneOption: String, CaseIterable, Identifiable {
    case formal = "formale"
    case informal = "informale"
    case friendly = "amichevole"
    case professional = "professionale"
    case enthusiastic = "entusiasta"
    case calm = "calmo"

    var id: String { self.rawValue }

    func localizedTitle(localizationManager: LocalizationManager) -> String {
        return localizationManager.localizedString("tone.\(self.rawValue)", comment: self.rawValue.capitalized)
    }
}

struct PDFTextChunk {
    let content: String
    let chunkIndex: Int
    let totalChunks: Int

    static let maxChunkSize = 2000
}

struct PDFProcessingResult {
    let originalFileName: String
    let totalPages: Int
    let chunks: [PDFTextChunk]
    let summaries: [String]
    let finalSummary: String
    let processingDate: Date
}

struct ExportData {
    let originalText: String
    let processedText: String
    let action: TextProcessingAction
    let timestamp: Date
    let customTone: String?

    func toExportString(localizationManager: LocalizationManager) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short

        var result = """
        MINDSCRIBE EXPORT
        ================

        Data: \(dateFormatter.string(from: timestamp))
        Azione: \(action.localizedTitle(localizationManager: localizationManager))
        """

        if let tone = customTone {
            result += "\nTono: \(tone)"
        }

        result += """


        TESTO ORIGINALE:
        ---------------
        \(originalText)


        TESTO ELABORATO:
        ---------------
        \(processedText)
        """

        return result
    }
}

enum SupportedLanguage: String, CaseIterable, Identifiable {
    case italian = "it"
    case english = "en"

    var id: String { self.rawValue }

    var displayName: String {
        switch self {
        case .italian:
            return "Italiano"
        case .english:
            return "English"
        }
    }

    var flag: String {
        switch self {
        case .italian:
            return "🇮🇹"
        case .english:
            return "🇬🇧"
        }
    }
}

enum MindscribeError: LocalizedError {
    case llmNotAvailable
    case pdfReadingFailed
    case textTooShort
    case exportFailed
    case networkError

    var errorDescription: String? {
        switch self {
        case .llmNotAvailable:
            return NSLocalizedString("error.llm_not_available", comment: "Modello AI non disponibile")
        case .pdfReadingFailed:
            return NSLocalizedString("error.pdf_reading_failed", comment: "Impossibile leggere il PDF")
        case .textTooShort:
            return NSLocalizedString("error.text_too_short", comment: "Testo troppo corto")
        case .exportFailed:
            return NSLocalizedString("error.export_failed", comment: "Esportazione fallita")
        case .networkError:
            return NSLocalizedString("error.network_error", comment: "Errore di rete")
        }
    }
}

// MARK: - Localization Manager
class LocalizationManager: ObservableObject {
    @Published var currentLanguage: SupportedLanguage = .italian {
        didSet {
            print("🌍 DEBUG: LocalizationManager language changed to \(currentLanguage.displayName)")
        }
    }

    func localizedString(_ key: String, comment: String = "") -> String {
        let bundle: Bundle

        if let path = Bundle.main.path(forResource: currentLanguage.rawValue, ofType: "lproj"),
           let locBundle = Bundle(path: path) {
            bundle = locBundle
            print("🌍 DEBUG: Using bundle for \(currentLanguage.rawValue)")
        } else {
            bundle = Bundle.main
            print("⚠️ DEBUG: Fallback to main bundle")
        }

        let result = bundle.localizedString(forKey: key, value: comment, table: nil)
        print("🌍 DEBUG: Localized '\(key)' = '\(result)'")
        return result
    }
}