//
//  TextProcessorViewModel.swift
//  mindscribe
//
//  Created by Lorenzo_Antonelli on 21/09/25.
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class TextProcessorViewModel: ObservableObject {
    @Published var inputText: String = ""
    @Published var outputText: String = ""
    @Published var selectedAction: TextProcessingAction = .textSummary
    @Published var selectedTone: ToneOption = .formal
    @Published var processingState: ProcessingState = .idle
    @Published var isShowingDocumentPicker = false
    @Published var isShowingErrorAlert = false
    @Published var errorMessage: String = ""
    @Published var isShowingExportSheet = false
    @Published var currentLanguage: SupportedLanguage = .italian
    @Published var isLLMAvailable = true // Temporaneo per testing

    private let llmManager: LLMManaging
    private let pdfProcessor: PDFProcessing
    private let localizationManager: LocalizationManager

    var isProcessing: Bool {
        if case .processing = processingState {
            return true
        }
        return false
    }

    var hasResult: Bool {
        if case .success = processingState {
            return true
        }
        return false
    }

    var isInputValid: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var requiresToneSelection: Bool {
        selectedAction == .toneChange
    }

    var canExport: Bool {
        hasResult && !outputText.isEmpty
    }

    init(llmManager: LLMManaging? = nil, pdfProcessor: PDFProcessing = PDFProcessor(), localizationManager: LocalizationManager = LocalizationManager()) {
        if #available(iOS 26.0, *) {
            self.llmManager = llmManager ?? LLMManager()
        } else {
            // Fallback per versioni precedenti - potremmo implementare un MockLLMManager
            fatalError("Foundation Models requires iOS 26.0 or later")
        }
        self.pdfProcessor = pdfProcessor
        self.localizationManager = localizationManager
    }

    func processText() {
        print("🚀 DEBUG: processText() called")
        print("📊 DEBUG: Current state - isInputValid: \(isInputValid), isLLMAvailable: \(isLLMAvailable)")
        print("📊 DEBUG: Input text length: \(inputText.count)")
        print("📊 DEBUG: Selected action: \(selectedAction)")
        print("📊 DEBUG: Processing state: \(processingState)")

        Task {
            print("🔄 DEBUG: Starting performTextProcessing task")
            await performTextProcessing()
        }
    }

    func resetAll() {
        inputText = ""
        outputText = ""
        processingState = .idle
        errorMessage = ""
    }

    func resetOutput() {
        outputText = ""
        processingState = .idle
        errorMessage = ""
    }

    func selectPDFFile() {
        print("📄 DEBUG: selectPDFFile called")
        isShowingDocumentPicker = true
    }

    func processPDFFile(at url: URL) {
        print("📄 DEBUG: processPDFFile called with URL: \(url)")
        Task {
            await performPDFProcessing(url: url)
        }
    }

    private func performPDFProcessing(url: URL) async {
        print("📄 DEBUG: performPDFProcessing started")
        do {
            processingState = .processing
            let result = try await pdfProcessor.extractText(from: url)

            print("📄 DEBUG: PDF processed successfully. Text length: \(result.text.count)")

            inputText = result.text
            processingState = .idle

            print("✅ DEBUG: PDF text loaded into input field")
        } catch {
            print("❌ DEBUG: PDF processing failed: \(error)")
            await showError("Impossibile leggere il file PDF: \(error.localizedDescription)")
            processingState = .idle
        }
    }

    func exportResult() {
        guard canExport else { return }
        isShowingExportSheet = true
    }

    func changeLanguage(to language: SupportedLanguage) {
        print("🌍 DEBUG: ViewModel changing language to \(language.displayName)")
        currentLanguage = language
        UserDefaults.standard.set(language.rawValue, forKey: "selected_language")
        print("✅ DEBUG: ViewModel language changed and saved")
    }

    func copyResultToClipboard() {
        print("📋 DEBUG: Copy button tapped")
        guard !outputText.isEmpty else {
            print("❌ DEBUG: No output text to copy")
            return
        }

        #if os(iOS)
        UIPasteboard.general.string = outputText
        print("✅ DEBUG: Text copied to clipboard: \(outputText.prefix(50))...")
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(outputText, forType: .string)
        print("✅ DEBUG: Text copied to clipboard (macOS)")
        #endif
    }

    func checkLLMAvailability() async {
        print("🔍 DEBUG: checkLLMAvailability called")
        let available = await llmManager.isModelAvailable()
        print("🔍 DEBUG: LLM manager returned: \(available)")

        await MainActor.run {
            print("🔍 DEBUG: Updating isLLMAvailable on main actor from \(isLLMAvailable) to \(available)")
            isLLMAvailable = available
            print("✅ DEBUG: LLM availability updated to: \(isLLMAvailable)")
            // Forza l'aggiornamento dell'UI
            objectWillChange.send()
        }
    }

    private func performTextProcessing() async {
        print("⚡ DEBUG: performTextProcessing() started")
        print("📝 DEBUG: Input text: '\(inputText)'")
        print("🔍 DEBUG: Input valid: \(isInputValid)")
        print("🤖 DEBUG: LLM available: \(isLLMAvailable)")

        guard isInputValid else {
            print("❌ DEBUG: Input text too short")
            await showError(NSLocalizedString("error.text_too_short", comment: "Testo troppo corto"))
            return
        }

        guard isLLMAvailable else {
            print("❌ DEBUG: LLM not available")
            await showError(NSLocalizedString("error.llm_not_available", comment: "Modello AI non disponibile"))
            return
        }

        print("🔄 DEBUG: Setting processing state")
        processingState = .processing

        do {
            let customTone = requiresToneSelection ? selectedTone.rawValue : nil
            let prompt = selectedAction.getPrompt(for: inputText, customTone: customTone)
            print("📋 DEBUG: Generated prompt: \(prompt)")

            print("🚀 DEBUG: Calling LLM...")
            let result = try await llmManager.processText(prompt, retryCount: 0)
            print("✅ DEBUG: LLM returned: \(result)")

            outputText = result
            processingState = .success(result)
            print("✅ DEBUG: Processing completed successfully")

        } catch {
            print("❌ DEBUG: Processing error: \(error)")
            await handleProcessingError(error)
        }
    }


    private func handleProcessingError(_ error: Error) async {
        let errorMsg: String

        if let mindscribeError = error as? MindscribeError {
            errorMsg = mindscribeError.localizedDescription
        } else {
            errorMsg = error.localizedDescription
        }

        processingState = .error(errorMsg)
        await showError(errorMsg)
    }

    private func showError(_ message: String) async {
        errorMessage = message
        isShowingErrorAlert = true
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    func createExportData() -> ExportData? {
        guard hasResult else { return nil }

        return ExportData(
            originalText: inputText,
            processedText: outputText,
            action: selectedAction,
            timestamp: Date(),
            customTone: requiresToneSelection ? selectedTone.rawValue : nil
        )
    }

    func getExportFileURL() -> URL? {
        guard let exportData = createExportData() else { return nil }

        let documentsPath = FileManager.default.temporaryDirectory
        let fileName = "Mindscribe_Export_\(Int(Date().timeIntervalSince1970)).txt"
        let fileURL = documentsPath.appendingPathComponent(fileName)

        do {
            try exportData.toExportString(localizationManager: localizationManager).write(to: fileURL, atomically: true, encoding: .utf8)
            return fileURL
        } catch {
            Task {
                await showError(NSLocalizedString("error.export_failed", comment: "Esportazione fallita"))
            }
            return nil
        }
    }

    func dismissError() {
        isShowingErrorAlert = false
        errorMessage = ""
    }

    func dismissExportSheet() {
        isShowingExportSheet = false
    }

    func dismissDocumentPicker() {
        isShowingDocumentPicker = false
    }

    func refreshLLMStatus() {
        Task {
            await checkLLMAvailability()
        }
    }


}