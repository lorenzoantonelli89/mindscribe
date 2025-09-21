//
//  LLMManager.swift
//  mindscribe
//
//  Created by Lorenzo_Antonelli on 21/09/25.
//

import Foundation
import FoundationModels

protocol LLMManaging {
    func isModelAvailable() async -> Bool
    func processText(_ prompt: String, retryCount: Int) async throws -> String
    func processPDFChunk(_ chunk: PDFTextChunk) async throws -> String
    func combineSummaries(_ summaries: [String]) async throws -> String
    func processCompletePDF(extractedText: String, fileName: String, totalPages: Int) async throws -> PDFProcessingResult
}

// MARK: - Configuration Structures

struct LengthBudget {
    let minWords: Int
    let targetPercent: Double
    let maxWords: Int
    
    static let summary = LengthBudget(minWords: 20, targetPercent: 0.15, maxWords: 200)
    static let chunk = LengthBudget(minWords: 15, targetPercent: 0.20, maxWords: 100)
}

struct LLMStylePreset {
    enum Tone: String, CaseIterable {
        case formal = "formale"
        case professional = "professionale"
        case informal = "informale"
        case friendly = "amichevole"
        case enthusiastic = "entusiasta"
        case calm = "calmo"
        
        var isFormal: Bool {
            return self == .formal || self == .professional
        }
        
        var allowsEmojis: Bool {
            return self == .informal || self == .friendly
        }
    }
    
    let tone: Tone
    let includeSubjectLine: Bool
    let bulletsLabels: [String]
    
    static let defaultPreset = LLMStylePreset(
        tone: .formal,
        includeSubjectLine: true,
        bulletsLabels: ["Diffusione", "Benefici", "Criticità", "Azioni"]
    )
}

// MARK: - LLMManager Implementation

@available(iOS 26.0, *)
final class LLMManager: LLMManaging, ObservableObject {
    private let maxRetryCount = 3
    private let retryDelay: TimeInterval = 2.0
    private let summaryBudget = LengthBudget.summary
    private let chunkBudget = LengthBudget.chunk
    private let defaultPreset = LLMStylePreset.defaultPreset

    // Foundation Models session (lazy per evitare blocchi all'avvio)
    private lazy var languageModelSession = LanguageModelSession()
    
    // System prompt per LLM
    private let systemPrompt = """
    Sei un assistente che riscrive testi SENZA introdurre informazioni non presenti.
    Mantieni la lingua e la terminologia dell'input.
    Rispetta i marker [TASK=...], le REGOLE DI LUNGHEZZA e di QUALITÀ.
    In caso di ambiguità, preferisci concisione e fedeltà al testo.
    """

    init() {
        loadCoreMLModel()
    }
    
    private func loadCoreMLModel() {
        print("🤖 DEBUG: Caricando Foundation Models")
        print("📋 Caratteristiche:")
        print("  - LLM on-device Apple")
        print("  - Privacy totale")
        print("  - Performance ottimizzate")
        print("  - Prompt strutturati supportati")
    }

    func isModelAvailable() async -> Bool {
        print("🤖 DEBUG: LLMManager isModelAvailable called")

        // Timeout rapido per evitare blocchi all'avvio
        return await withTimeout(seconds: 3) {
            switch SystemLanguageModel.default.availability {
            case .available:
                print("🤖 DEBUG: Foundation Models available: true")
                return true
            case .unavailable(let reason):
                let reasonString = switch reason {
                case .appleIntelligenceNotEnabled:
                    "Apple Intelligence not enabled"
                case .deviceNotEligible:
                    "Device not eligible"
                case .modelNotReady:
                    "Model not ready"
                @unknown default:
                    "Unknown reason"
                }
                print("❌ DEBUG: Foundation Models unavailable: \(reasonString)")
                return false
            }
        } ?? false
    }

    private func withTimeout<T>(seconds: TimeInterval, operation: @escaping @Sendable () async -> T) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask {
                await operation()
            }

            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                return nil
            }

            for await result in group {
                if let result = result {
                    group.cancelAll()
                    return result
                }
            }
            return nil
        }
    }

    func processText(_ prompt: String, retryCount: Int = 0) async throws -> String {
        print("🤖 DEBUG: LLMManager.processText called with prompt length: \(prompt.count)")
        print("🤖 DEBUG: Retry count: \(retryCount)")

        let modelAvailable = await isModelAvailable()
        guard modelAvailable else {
            throw MindscribeError.llmNotAvailable
        }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty else {
            throw MindscribeError.textTooShort
        }

        do {
            let processedText = try await performLLMInference(prompt: prompt)
            return processedText
        } catch {
            if retryCount < maxRetryCount {
                try await Task.sleep(nanoseconds: UInt64(retryDelay * 1_000_000_000))
                return try await processText(prompt, retryCount: retryCount + 1)
            } else {
                throw error
            }
        }
    }

    func processPDFChunk(_ chunk: PDFTextChunk) async throws -> String {
        let targetWords = calculateWordBudget(for: chunk.content, budget: chunkBudget)
        
        let summaryPrompt = """
        [TASK=RIASSUNTO_CHUNK]
        
        Crea un riassunto conciso del seguente testo (parte \(chunk.chunkIndex + 1) di \(chunk.totalChunks)).
        
        REGOLE:
        - Obiettivo: ~\(targetWords) parole (±10%)
        - Un solo paragrafo fluido
        - Mantieni solo informazioni presenti nel testo
        - Non aggiungere conclusioni generiche
        - Mantieni la lingua originale
        
        TESTO:
        \(chunk.content)
        """

        return try await processText(summaryPrompt, retryCount: 0)
    }

    func combineSummaries(_ summaries: [String]) async throws -> String {
        guard !summaries.isEmpty else {
            throw MindscribeError.textTooShort
        }

        if summaries.count == 1 {
            return summaries.first!
        }

        let combinedText = summaries.enumerated().map { index, summary in
            "Sezione \(index + 1):\n\(summary)"
        }.joined(separator: "\n\n")
        
        let _ = wordCount(combinedText)
        let targetWords = calculateWordBudget(for: combinedText, budget: summaryBudget)

        let finalPrompt = """
        [TASK=RIASSUNTO_FINALE]
        
        Combina i seguenti riassunti parziali in un riassunto finale coerente.
        
        REGOLE:
        - Obiettivo: ~\(targetWords) parole (±10%)
        - Elimina ripetizioni e ridondanze
        - Organizza le informazioni in modo logico
        - Mantieni solo contenuti presenti nei riassunti
        - Un testo fluido e ben strutturato
        
        RIASSUNTI PARZIALI:
        \(combinedText)
        """

        return try await processText(finalPrompt, retryCount: 0)
    }

    func processCompletePDF(extractedText: String, fileName: String, totalPages: Int) async throws -> PDFProcessingResult {
        let chunks = createTextChunks(from: extractedText)
        let summaries = try await processPDFChunks(chunks)
        let finalSummary = try await combineSummaries(summaries)

        return PDFProcessingResult(
            originalFileName: fileName,
            totalPages: totalPages,
            chunks: chunks,
            summaries: summaries,
            finalSummary: finalSummary,
            processingDate: Date()
        )
    }

    // MARK: - Private Methods

    private func performLLMInference(prompt: String) async throws -> String {
        print("�� DEBUG: performLLMInference called with prompt: \(prompt.prefix(50))...")

        do {
            // Usa Foundation Models API corretta
            let fullPrompt = "\(systemPrompt)\n\n\(prompt)"
            let response = try await languageModelSession.respond(to: fullPrompt)

            print("🤖 DEBUG: Foundation Models response: \(response.content.prefix(100))...")
            return response.content

        } catch {
            print("❌ DEBUG: Foundation Models error: \(error)")
            throw MindscribeError.llmNotAvailable
        }
    }

    // MARK: - Helper Functions

    private func wordCount(_ text: String) -> Int {
        return text.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .count
    }

    private func clamp<T: Comparable>(_ value: T, min: T, max: T) -> T {
        return Swift.max(min, Swift.min(max, value))
    }

    private func calculateWordBudget(for text: String, budget: LengthBudget) -> Int {
        let textWords = wordCount(text)
        let targetWords = Int(Double(textWords) * budget.targetPercent)
        return clamp(targetWords, min: budget.minWords, max: budget.maxWords)
    }

    private func generateKeyPoints(from text: String) -> String {
        let _ = calculateWordBudget(for: text, budget: LengthBudget(minWords: 50, targetPercent: 0.10, maxWords: 150))
        
        let prompt = """
        [TASK=PUNTI_CHIAVE]
        
        Estrai i punti chiave dal testo seguente.
        
        REGOLE:
        - 4-8 bullet points
        - Formato: "• **Categoria**: contenuto"
        - Categorie disponibili: Diffusione, Benefici, Criticità, Azioni
        - Usa solo categorie realmente presenti nel testo
        - Non aggiungere informazioni non presenti
        - Mantieni la lingua originale
        
        TESTO:
        \(text)
        """
        
        return prompt
    }

    private func generateToneChange(for text: String, tone: LLMStylePreset.Tone) -> String {
        let toneRules = getToneRules(for: tone)
        
        let prompt = """
        [TASK=CAMBIO_TONO]
        
        Modifica il tono del seguente testo rendendolo \(tone.rawValue).
        
        REGOLE DI TONO:
        \(toneRules)
        
        REGOLE GENERALI:
        - Mantieni il significato originale
        - Non aggiungere informazioni non presenti
        - Mantieni la lingua originale
        - Coerenza completa nel registro linguistico
        
        TESTO:
        \(text)
        """
        
        return prompt
    }

    private func getToneRules(for tone: LLMStylePreset.Tone) -> String {
        switch tone {
        case .formal, .professional:
            return """
            - Registro formale e distaccato
            - Usa "Lei" e forme di cortesia
            - Nessuna emoji o espressioni colloquiali
            - Struttura professionale
            """
        case .informal:
            return """
            - Registro colloquiale e diretto
            - Usa "tu" e forme informali
            - Può includere emoji appropriate
            - Linguaggio naturale e spontaneo
            """
        case .friendly:
            return """
            - Tono cordiale e accogliente
            - Usa "tu" e forme amichevoli
            - Può includere emoji positive
            - Espressioni calorose e positive
            """
        case .enthusiastic:
            return """
            - Tono energico e motivante
            - Usa esclamazioni appropriate
            - Linguaggio dinamico e coinvolgente
            - Esprime entusiasmo genuino
            """
        case .calm:
            return """
            - Tono rilassato e pacato
            - Evita esclamazioni eccessive
            - Linguaggio tranquillo e rassicurante
            - Promuove serenità e calma
            """
        }
    }



    // MARK: - Foundation Models Implementation
    
    // Nota: Foundation Models gestirà automaticamente i nostri prompt strutturati
    // I prompt con [TASK=...] e le regole specifiche saranno processati dal modello

    // MARK: - PDF Processing Methods

    func processPDFChunks(_ chunks: [PDFTextChunk]) async throws -> [String] {
        var summaries: [String] = []

        for chunk in chunks {
            let summary = try await processPDFChunk(chunk)
            summaries.append(summary)
            try await Task.sleep(nanoseconds: 500_000_000)
        }

        return summaries
    }

    private func createTextChunks(from text: String) -> [PDFTextChunk] {
        let cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let chunkSize = PDFTextChunk.maxChunkSize

        var chunks: [PDFTextChunk] = []
        var startIndex = cleanText.startIndex
        var chunkIndex = 0

        while startIndex < cleanText.endIndex {
            let endIndex = cleanText.index(startIndex, offsetBy: min(chunkSize, cleanText.distance(from: startIndex, to: cleanText.endIndex)), limitedBy: cleanText.endIndex) ?? cleanText.endIndex

            let chunkContent = String(cleanText[startIndex..<endIndex])

            let chunk = PDFTextChunk(
                content: chunkContent,
                chunkIndex: chunkIndex,
                totalChunks: 0
            )

            chunks.append(chunk)
            startIndex = endIndex
            chunkIndex += 1
        }

        let totalChunks = chunks.count
        chunks = chunks.map { chunk in
            PDFTextChunk(
                content: chunk.content,
                chunkIndex: chunk.chunkIndex,
                totalChunks: totalChunks
            )
        }

        return chunks
    }
}