//
//  ContentView.swift
//  mindscribe
//
//  Created by Lorenzo_Antonelli on 21/09/25.
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject private var viewModel: TextProcessorViewModel
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingLanguageSelection = false

    init(viewModel: TextProcessorViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    inputSection
                    actionSelectionSection

                    if viewModel.requiresToneSelection {
                        toneSelectionSection
                    }

                    controlButtonsSection

                    if viewModel.hasResult || viewModel.isProcessing {
                        outputSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .navigationTitle("Mindscribe")
            .navigationBarTitleDisplayMode(.large)
            .background(backgroundColor.ignoresSafeArea())
            .onAppear {
                Task {
                    // Delay per permettere all'UI di caricarsi completamente
                    try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 secondi
                    await viewModel.checkLLMAvailability()
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .sheet(isPresented: $viewModel.isShowingDocumentPicker) {
            DocumentPicker { url in
                print("📄 DEBUG: DocumentPicker closure called, about to call processPDFFile")
                viewModel.processPDFFile(at: url)
            }
        }
        .sheet(isPresented: $viewModel.isShowingExportSheet) {
            ExportSheet(viewModel: viewModel)
        }
        .actionSheet(isPresented: $showingLanguageSelection) {
            languageSelectionSheet
        }
        .alert("Errore", isPresented: $viewModel.isShowingErrorAlert) {
            Button("OK") {
                viewModel.dismissError()
            }
        } message: {
            Text(viewModel.errorMessage)
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                llmStatusIndicator
                Spacer()

                // Dark Mode Toggle - Temporaneamente disabilitato
                /*
                Button(action: {
                    print("🌙 DEBUG: Dark mode button tapped")
                    print("🌙 DEBUG: Current color scheme: \(colorScheme)")
                    withAnimation {
                        // Toggle tra dark, light e system
                        let newScheme: ColorScheme?
                        switch appState.preferredColorScheme {
                        case .dark:
                            newScheme = .light
                        case .light:
                            newScheme = nil // system
                        case nil:
                            newScheme = .dark
                        @unknown default:
                            newScheme = .dark
                        }
                        print("🌙 DEBUG: Changing to scheme: \(String(describing: newScheme))")
                        appState.changeColorScheme(to: newScheme)
                        print("✅ DEBUG: Dark mode change requested")
                    }
                }) {
                    Image(systemName: darkModeIcon)
                        .foregroundColor(.blue)
                        .font(.system(size: 16))
                        .padding(8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                }
                */

                // Language Selection
                Button(action: {
                    showingLanguageSelection = true
                }) {
                    HStack(spacing: 6) {
                        Text(appState.currentLanguage.flag)
                        Text(appState.currentLanguage.displayName)
                            .font(.caption)
                            .foregroundColor(secondaryTextColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(16)
                }
            }
        }
    }

    private var llmStatusIndicator: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(viewModel.isLLMAvailable ? Color.green : Color.red)
                .frame(width: 8, height: 8)

            Text(viewModel.isLLMAvailable ?
                appState.localizationManager.localizedString("status.ai_available", comment: "AI Disponibile") :
                appState.localizationManager.localizedString("status.ai_not_available", comment: "AI Non Disponibile"))
                .font(.caption)
                .foregroundColor(secondaryTextColor)
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(appState.localizationManager.localizedString("input.title", comment: "Inserisci il testo"))
                    .font(.headline)
                    .foregroundColor(primaryTextColor)

                Spacer()

                // Test Text Button
                Button(action: {
                    print("🧪 DEBUG: Test text button tapped")
                    viewModel.inputText = "Ciao, volevo informarti che la riunione di domani è stata spostata alle 15:00. Fammi sapere se va bene per te. Grazie!"
                    print("✅ DEBUG: Test text added")
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "text.bubble")
                        Text(appState.localizationManager.localizedString("button.test", comment: "Test"))
                    }
                    .font(.caption)
                    .foregroundColor(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }

                // Paste Button
                Button(action: {
                    pasteFromClipboard()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.clipboard")
                        Text(appState.localizationManager.localizedString("button.paste", comment: "Incolla"))
                    }
                    .font(.caption)
                    .foregroundColor(.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(8)
                }

                // PDF Button
                Button(action: {
                    viewModel.selectPDFFile()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.fill")
                        Text(appState.localizationManager.localizedString("button.pdf", comment: "PDF"))
                    }
                    .font(.caption)
                    .foregroundColor(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }
            }

            ZStack(alignment: .topLeading) {
                if viewModel.inputText.isEmpty {
                    Text(appState.localizationManager.localizedString("input.placeholder", comment: "Tocca qui per inserire il testo..."))
                        .foregroundColor(secondaryTextColor)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                }

                TextEditor(text: $viewModel.inputText)
                    .frame(minHeight: 120)
                    .padding(12)
                    .background(Color.clear)
                    .foregroundColor(primaryTextColor)
                    .disabled(viewModel.isProcessing)
            }
            .background(textFieldBackground)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: 1)
            )
        }
    }

    private var actionSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.localizationManager.localizedString("action.selection.title", comment: "Seleziona azione"))
                .font(.headline)
                .foregroundColor(primaryTextColor)

            // Griglia 2x2 per le actions
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(TextProcessingAction.allCases) { action in
                    ActionButton(
                        action: action,
                        isSelected: viewModel.selectedAction == action,
                        localizationManager: appState.localizationManager
                    ) {
                        viewModel.selectedAction = action
                    }
                    .disabled(viewModel.isProcessing)
                }
            }
        }
    }

    private var toneSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.localizationManager.localizedString("tone.selection.title", comment: "Seleziona tono"))
                .font(.headline)
                .foregroundColor(primaryTextColor)

            // Chip orizzontali per i toni
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ToneOption.allCases) { tone in
                        ToneChip(
                            tone: tone,
                            isSelected: viewModel.selectedTone == tone,
                            localizationManager: appState.localizationManager
                        ) {
                            viewModel.selectedTone = tone
                        }
                        .disabled(viewModel.isProcessing)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private var controlButtonsSection: some View {
        HStack(spacing: 16) {
            Button(appState.localizationManager.localizedString("button.reset", comment: "Reset")) {
                viewModel.resetAll()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(viewModel.isProcessing)

            Button(action: {
                print("🔘 DEBUG: Elaborate button pressed!")
                print("🔘 DEBUG: Button enabled state - isInputValid: \(viewModel.isInputValid), isProcessing: \(viewModel.isProcessing), isLLMAvailable: \(viewModel.isLLMAvailable)")
                viewModel.processText()
            }) {
                HStack {
                    if viewModel.isProcessing {
                        ProgressView()
                            .scaleEffect(0.8)
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    } else {
                        Image(systemName: "wand.and.rays")
                    }

                    Text(viewModel.isProcessing ?
                        appState.localizationManager.localizedString("button.processing", comment: "Elaborando...") :
                        appState.localizationManager.localizedString("button.elaborate", comment: "Elabora"))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!viewModel.isInputValid || viewModel.isProcessing || !viewModel.isLLMAvailable)
            .onAppear {
                print("🔘 DEBUG: Button disabled state - !isInputValid: \(!viewModel.isInputValid), isProcessing: \(viewModel.isProcessing), !isLLMAvailable: \(!viewModel.isLLMAvailable)")
                print("🔘 DEBUG: Overall disabled: \(!viewModel.isInputValid || viewModel.isProcessing || !viewModel.isLLMAvailable)")
            }
            .onChange(of: viewModel.isLLMAvailable) { newValue in
                print("🔘 DEBUG: isLLMAvailable changed to: \(newValue)")
                print("🔘 DEBUG: Button should now be disabled: \(!viewModel.isInputValid || viewModel.isProcessing || !newValue)")
            }
            .onChange(of: viewModel.isInputValid) { newValue in
                print("🔘 DEBUG: isInputValid changed to: \(newValue)")
            }
            .onChange(of: viewModel.isProcessing) { newValue in
                print("🔘 DEBUG: isProcessing changed to: \(newValue)")
            }
        }
    }

    private var outputSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(appState.localizationManager.localizedString("result.title", comment: "Risultato"))
                    .font(.headline)
                    .foregroundColor(primaryTextColor)

                Spacer()

                if viewModel.canExport {
                    HStack(spacing: 12) {
                        Button(action: {
                            viewModel.copyResultToClipboard()
                        }) {
                            Image(systemName: "doc.on.doc")
                                .foregroundColor(.blue)
                        }

                        Button(action: {
                            viewModel.exportResult()
                        }) {
                            Image(systemName: "square.and.arrow.up")
                                .foregroundColor(.blue)
                        }
                    }
                }
            }

            if viewModel.isProcessing {
                ProcessingView(textColor: secondaryTextColor)
            } else {
                ScrollView {
                    Text(viewModel.outputText)
                        .font(.body)
                        .foregroundColor(primaryTextColor)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(textFieldBackground)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(borderColor, lineWidth: 1)
                        )
                }
                .frame(maxHeight: 300)
                .clipped()
            }
        }
    }

    private var languageSelectionSheet: ActionSheet {
        ActionSheet(
            title: Text(appState.localizationManager.localizedString("language.selection.title", comment: "Seleziona Lingua")),
            buttons: SupportedLanguage.allCases.map { language in
                .default(Text("\(language.flag) \(language.displayName)")) {
                    print("🌍 DEBUG: Language change to \(language.displayName)")
                    appState.changeLanguage(to: language)
                    viewModel.changeLanguage(to: language)
                    print("✅ DEBUG: Language change completed")
                }
            } + [.cancel(Text(appState.localizationManager.localizedString("button.cancel", comment: "Annulla")))]
        )
    }

    private var backgroundColor: Color {
        let isDark = effectiveColorScheme == .dark
        return isDark ? Color.black : Color(.systemGroupedBackground)
    }

    private var textFieldBackground: Color {
        let isDark = effectiveColorScheme == .dark
        return isDark ? Color(.systemGray5) : Color.white
    }

    private var primaryTextColor: Color {
        let isDark = effectiveColorScheme == .dark
        return isDark ? Color.white : Color.black
    }

    private var secondaryTextColor: Color {
        let isDark = effectiveColorScheme == .dark
        return isDark ? Color(.systemGray) : Color.secondary
    }

    private var effectiveColorScheme: ColorScheme {
        if let preferred = appState.preferredColorScheme {
            return preferred
        } else {
            return colorScheme
        }
    }

    private var borderColor: Color {
        let isDark = effectiveColorScheme == .dark
        return isDark ? Color(.systemGray3) : Color(.systemGray4)
    }

    private var darkModeIcon: String {
        switch appState.preferredColorScheme {
        case .dark:
            return "sun.max.fill"
        case .light:
            return "moon.fill"
        case nil:
            return "circle.lefthalf.filled"
        @unknown default:
            return "moon.fill"
        }
    }

    // MARK: - Helper Functions
    private func pasteFromClipboard() {
        print("🔍 DEBUG: Paste button tapped")
        #if os(iOS)
        if let clipboardText = UIPasteboard.general.string {
            print("📋 DEBUG: Found clipboard text: \(clipboardText)")
            viewModel.inputText = clipboardText
            print("✅ DEBUG: Text pasted successfully")
        } else {
            print("❌ DEBUG: No text in clipboard")
        }
        #endif
    }
}

struct ProcessingView: View {
    let textColor: Color

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .scaleEffect(0.8)

            Text(NSLocalizedString("processing.title", comment: "Elaborazione in corso..."))
                .font(.body)
                .foregroundColor(textColor)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(12)
    }
}

struct DocumentPicker: UIViewControllerRepresentable {
    let onPDFSelected: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: PDFProcessor.supportedDocumentTypes())
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPicker

        init(_ parent: DocumentPicker) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            print("📄 DEBUG: DocumentPicker didPickDocumentsAt called with \(urls.count) URLs")
            guard let url = urls.first else {
                print("❌ DEBUG: No URL found in DocumentPicker")
                return
            }

            print("📄 DEBUG: Selected PDF URL: \(url)")
            print("📄 DEBUG: URL path: \(url.path)")
            print("📄 DEBUG: URL absoluteString: \(url.absoluteString)")
            print("📄 DEBUG: URL isSecurityScoped: \(url.isFileURL)")

            // Verifica che possiamo accedere al file prima di passarlo al processore
            let canAccess = url.startAccessingSecurityScopedResource()
            print("📄 DEBUG: Can access security scoped resource: \(canAccess)")

            defer {
                if canAccess {
                    print("📄 DEBUG: Stopping access to security scoped resource in DocumentPicker")
                    url.stopAccessingSecurityScopedResource()
                }
            }

            // Test di lettura base
            let isReadable = FileManager.default.isReadableFile(atPath: url.path)
            print("📄 DEBUG: File is readable: \(isReadable)")

            if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) {
                print("📄 DEBUG: File attributes: \(attributes)")
            } else {
                print("❌ DEBUG: Could not get file attributes")
            }

            parent.onPDFSelected(url)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            print("📄 DEBUG: DocumentPicker was cancelled")
        }
    }
}

struct ExportSheet: View {
    @ObservedObject var viewModel: TextProcessorViewModel
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text(NSLocalizedString("export.title", comment: "Esporta Risultato"))
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.top)

                VStack(spacing: 16) {
                    ExportOptionButton(
                        title: NSLocalizedString("export.share", comment: "Condividi"),
                        icon: "square.and.arrow.up",
                        action: {
                            shareResult()
                        }
                    )

                    ExportOptionButton(
                        title: NSLocalizedString("export.save_to_files", comment: "Salva in File"),
                        icon: "folder",
                        action: {
                            saveToFiles()
                        }
                    )

                    ExportOptionButton(
                        title: NSLocalizedString("export.copy_to_clipboard", comment: "Copia negli Appunti"),
                        icon: "doc.on.doc",
                        action: {
                            viewModel.copyResultToClipboard()
                            presentationMode.wrappedValue.dismiss()
                        }
                    )
                }

                Spacer()
            }
            .padding()
            .navigationBarItems(trailing: Button(NSLocalizedString("button.close", comment: "Chiudi")) {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }

    private func shareResult() {
        guard let url = viewModel.getExportFileURL() else { return }

        let activityController = UIActivityViewController(
            activityItems: [url],
            applicationActivities: nil
        )

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityController, animated: true)
        }

        presentationMode.wrappedValue.dismiss()
    }

    private func saveToFiles() {
        guard let url = viewModel.getExportFileURL() else { return }

        let documentPicker = UIDocumentPickerViewController(forExporting: [url])
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(documentPicker, animated: true)
        }

        presentationMode.wrappedValue.dismiss()
    }
}

struct ExportOptionButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .frame(width: 24)

                Text(title)
                    .fontWeight(.medium)

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(12)
        }
        .foregroundColor(.primary)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(12)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.blue)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.blue, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct ActionButton: View {
    let action: TextProcessingAction
    let isSelected: Bool
    let localizationManager: LocalizationManager
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                Image(systemName: iconForAction(action))
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? .white : .blue)

                Text(action.localizedTitle(localizationManager: localizationManager))
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(height: 80)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.blue : Color.blue.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.blue, lineWidth: isSelected ? 0 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func iconForAction(_ action: TextProcessingAction) -> String {
        switch action {
        case .mailFormatting:
            return "envelope.fill"
        case .toneChange:
            return "theatermasks.fill"
        case .textSummary:
            return "doc.text.fill"
        case .createNotes:
            return "note.text"
        }
    }
}

struct ToneChip: View {
    let tone: ToneOption
    let isSelected: Bool
    let localizationManager: LocalizationManager
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(tone.localizedTitle(localizationManager: localizationManager))
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(isSelected ? .white : .blue)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Color.blue : Color.blue.opacity(0.1))
                .cornerRadius(20)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.blue, lineWidth: isSelected ? 0 : 1)
                )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    let appState = AppState()
    return ContentView(viewModel: TextProcessorViewModel(localizationManager: appState.localizationManager))
        .environmentObject(appState)
}