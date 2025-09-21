# Mindscribe

**Mindscribe** è un'applicazione iOS nativa sviluppata in Swift e SwiftUI che utilizza i Foundation Models di Apple per l'elaborazione avanzata del testo e dei documenti PDF. L'app segue rigorosamente il pattern architetturale **MVVM** e implementa le migliori pratiche di sviluppo iOS.

## 🚀 Caratteristiche Principali

### ✨ Elaborazione del Testo AI
- **Formattazione Mail**: Trasforma qualsiasi testo in una bozza di email professionale
- **Cambio Tono**: Modifica il tono del testo (formale, informale, amichevole, professionale, entusiasta, calmo)
- **Riassunto Intelligente**: Crea riassunti concisi mantenendo i punti chiave
- **Creazione Appunti**: Estrae e formatta i punti principali in liste organizzate

### 📄 Elaborazione PDF Avanzata
- Estrazione automatica del testo dai documenti PDF
- Suddivisione intelligente in chunks da 2000 caratteri
- Elaborazione sequenziale di ogni sezione
- Combinazione dei riassunti in un documento finale coerente

### 🌍 Supporto Multilingua
- **Italiano** e **Inglese** completamente localizzati
- Switch dinamico della lingua senza riavvio
- Interfaccia adattiva al locale del dispositivo

### 🎨 Design e Accessibilità
- Interfaccia minimale e intuitiva
- Supporto completo per Dark Mode e Light Mode
- Pieno supporto VoiceOver e tecnologie assistive
- Design responsive per iPhone e iPad

### 💾 Export e Condivisione
- Export in formato testo strutturato
- Condivisione tramite Share Sheet di iOS
- Salvataggio diretto nell'app File
- Copia rapida negli appunti

## 📱 Requisiti di Sistema

- **iOS 17.0+** (richiesto per Foundation Models)
- **Xcode 15.0+** per lo sviluppo
- **Swift 5.9+**
- Dispositivo con supporto Apple Intelligence (raccomandato)

## 🏗️ Architettura del Progetto

L'applicazione segue il pattern **MVVM** con separazione netta delle responsabilità:

```
Mindscribe/
├── MindscribeApp.swift                 # Entry point dell'app
├── Views/
│   └── ContentView.swift              # Interface utente principale
├── ViewModels/
│   └── TextProcessorViewModel.swift   # Logica di presentazione e stato
├── Models/
│   ├── LLMManager.swift               # Gestione Foundation Models
│   ├── PDFProcessor.swift             # Elaborazione documenti PDF
│   └── DataTypes.swift                # Tipi di dati e enum
├── Resources/
│   ├── Localizable.strings            # Localizzazione italiana
│   └── en.lproj/
│       └── Localizable.strings        # Localizzazione inglese
└── Info.plist                         # Configurazioni app
```

### 🔧 Componenti Architetturali

#### **Model Layer**
- **LLMManager**: Implementa il protocollo `LLMManaging` per l'interfaccia con Foundation Models
- **PDFProcessor**: Gestisce l'estrazione e il chunking del testo dai PDF usando PDFKit
- **DataTypes**: Definisce tutti i tipi di dati, enum e strutture utilizzate

#### **ViewModel Layer**
- **TextProcessorViewModel**: ObservableObject che gestisce lo stato dell'UI e coordina le operazioni
- Implementa il binding reattivo con SwiftUI tramite `@Published`
- Gestisce gli stati di caricamento, errore e successo

#### **View Layer**
- **ContentView**: Interfaccia utente principale con binding MVVM
- Componenti UI modulari e riutilizzabili
- Gestione nativa di sheet, alert e navigation

## 🛠️ Setup e Installazione

### 1. Clona il Repository
```bash
git clone [repository-url]
cd mindscribe
```

### 2. Configura Xcode
1. Apri `Mindscribe.xcodeproj` in Xcode 15+
2. Configura il Team di sviluppo in **Signing & Capabilities**
3. Verifica che il Bundle Identifier sia univoco
4. Abilita le capacità necessarie:
   - **File Provider** (per l'accesso ai file)
   - **Document Browser** (per la selezione PDF)

### 3. Configura Foundation Models
```swift
// In LLMManager.swift, sostituisci il metodo performLLMInference
// con l'implementazione reale di Foundation Models

private func performLLMInference(prompt: String) async throws -> String {
    // Implementazione Foundation Models qui
    // Esempio: return try await foundationModel.generateText(from: prompt)
}
```

### 4. Build e Run
1. Seleziona un dispositivo iOS 17+ o simulatore
2. Premi `Cmd + R` per build e run
3. L'app si avvierà con l'interfaccia principale

## 📋 Guida all'Uso

### Elaborazione Testo Base
1. Inserisci il testo nell'area di input
2. Seleziona l'azione desiderata dal picker
3. Per "Cambio Tono", seleziona il tono specifico
4. Tocca "Elabora" per avviare l'AI
5. Il risultato apparirà nell'area output

### Elaborazione PDF
1. Tocca il pulsante "PDF" accanto all'area di input
2. Seleziona un file PDF dal document picker
3. L'app estrarrà automaticamente il testo
4. Ogni sezione verrà elaborata e riassunta
5. Il riassunto finale sarà mostrato nell'output

### Export e Condivisione
1. Dopo l'elaborazione, tocca l'icona di export
2. Scegli tra:
   - **Condividi**: Usa il share sheet di iOS
   - **Salva in File**: Salva direttamente nell'app File
   - **Copia**: Copia il risultato negli appunti

### Cambio Lingua
1. Tocca la bandiera nell'header
2. Seleziona tra Italiano e Inglese
3. L'interfaccia si aggiornerà immediatamente

## 🔧 Personalizzazione e Estensioni

### Aggiungere Nuove Azioni di Elaborazione
1. Estendi l'enum `TextProcessingAction` in `DataTypes.swift`
2. Aggiungi il caso alla localizzazione
3. Implementa il prompt nel metodo `getPrompt`

### Supporto per Altri Formati File
1. Estendi `PDFProcessor` per supportare nuovi tipi
2. Aggiorna `Info.plist` con i nuovi UTI
3. Modifica il document picker per includere i nuovi tipi

### Personalizzazione UI
- Modifica i colori in `ContentView.swift`
- Personalizza gli stili dei pulsanti
- Aggiungi animazioni custom

## 🧪 Testing e Debugging

### Modalità Debug
L'app include logging estensivo in modalità debug:
```swift
#if DEBUG
print("🚀 Mindscribe App launched successfully")
print("📱 iOS Version: \(UIDevice.current.systemVersion)")
#endif
```

### Testing delle Funzionalità
1. **LLM Testing**: Usa il mock response per testare senza API reale
2. **PDF Testing**: Testa con PDF di diverse dimensioni e formati
3. **UI Testing**: Verifica la reattività su diversi dispositivi

### Gestione Errori
L'app gestisce diversi tipi di errore:
- Modello AI non disponibile
- Errori di lettura PDF
- Problemi di rete
- File corrotti o protetti

## 📝 Note Importanti

### Foundation Models
- Attualmente l'app include un'implementazione mock
- Per la produzione, sostituisci con l'API reale di Foundation Models
- Testa su dispositivi con Apple Intelligence per prestazioni ottimali

### Performance
- I PDF grandi vengono processati in chunk per evitare timeout
- Piccole pause tra le elaborazioni prevengono il sovraccarico
- Uso di `autoreleasepool` per gestione memoria efficiente

### Privacy e Sicurezza
- Tutti i dati vengono elaborati on-device
- Nessun dato viene inviato a server esterni
- File temporanei vengono automaticamente puliti

## 🤝 Contributi

Per contribuire al progetto:
1. Fai un fork del repository
2. Crea un branch per la tua feature (`git checkout -b feature/amazing-feature`)
3. Commit le modifiche (`git commit -m 'Add amazing feature'`)
4. Push al branch (`git push origin feature/amazing-feature`)
5. Apri una Pull Request

## 📄 Licenza

Questo progetto è distribuito sotto licenza MIT. Vedi il file `LICENSE` per i dettagli.

## 🆘 Supporto

Per supporto e domande:
- Apri un Issue su GitHub
- Consulta la documentazione del codice
- Verifica i log di debug in modalità sviluppo

---

**Mindscribe** - Elaborazione intelligente del testo con AI on-device per iOS