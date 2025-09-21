//
//  PDFProcessor.swift
//  mindscribe
//
//  Created by Lorenzo_Antonelli on 21/09/25.
//

import Foundation
import PDFKit
import UniformTypeIdentifiers

protocol PDFProcessing {
    func extractText(from url: URL) async throws -> (text: String, pageCount: Int, fileName: String)
    func isValidPDF(at url: URL) -> Bool
    func getPDFInfo(from url: URL) throws -> PDFDocumentInfo
}

struct PDFDocumentInfo {
    let fileName: String
    let pageCount: Int
    let fileSize: Int64
    let title: String?
    let author: String?
    let creationDate: Date?
    let isEncrypted: Bool
}

final class PDFProcessor: PDFProcessing, ObservableObject {
    private let supportedMimeTypes = ["application/pdf"]
    private let maxFileSize: Int64 = 50 * 1024 * 1024
    private let minTextLength = 10

    init() {}

    func extractText(from url: URL) async throws -> (text: String, pageCount: Int, fileName: String) {
        guard isValidPDF(at: url) else {
            throw MindscribeError.pdfReadingFailed
        }

        print("📁 DEBUG: Attempting to access PDF at: \(url.path)")

        let accessGranted = url.startAccessingSecurityScopedResource()
        print("📁 DEBUG: Security scoped resource access granted: \(accessGranted)")

        let tempURL: URL

        if accessGranted {
            defer {
                print("📁 DEBUG: Stopping security scoped resource access")
                url.stopAccessingSecurityScopedResource()
            }

            // Copia il file in una posizione temporanea per evitare problemi di permessi
            tempURL = try await copyToTemporaryLocation(from: url)
            print("📁 DEBUG: File copied to temporary location: \(tempURL.path)")
        } else {
            // Se non possiamo accedere con security scope, prova direttamente
            tempURL = url
        }

        defer {
            // Pulisci il file temporaneo se creato
            if tempURL != url {
                try? FileManager.default.removeItem(at: tempURL)
                print("📁 DEBUG: Temporary file cleaned up")
            }
        }

        let fileSize = try getFileSize(at: tempURL)
        guard fileSize <= maxFileSize else {
            throw MindscribeError.pdfReadingFailed
        }

        // Verifica se il file esiste ed è leggibile
        guard FileManager.default.fileExists(atPath: tempURL.path) else {
            print("❌ DEBUG: File does not exist at path: \(tempURL.path)")
            throw MindscribeError.pdfReadingFailed
        }

        guard FileManager.default.isReadableFile(atPath: tempURL.path) else {
            print("❌ DEBUG: File is not readable at path: \(tempURL.path)")
            throw MindscribeError.pdfReadingFailed
        }

        print("📄 DEBUG: Creating PDFDocument from URL")
        guard let pdfDocument = PDFDocument(url: tempURL) else {
            print("❌ DEBUG: Failed to create PDFDocument")
            throw MindscribeError.pdfReadingFailed
        }

        if pdfDocument.isEncrypted {
            throw MindscribeError.pdfReadingFailed
        }

        let pageCount = pdfDocument.pageCount
        guard pageCount > 0 else {
            throw MindscribeError.pdfReadingFailed
        }

        let extractedText = await extractTextFromAllPages(document: pdfDocument)

        guard extractedText.count >= minTextLength else {
            throw MindscribeError.textTooShort
        }

        let fileName = url.lastPathComponent

        return (text: extractedText, pageCount: pageCount, fileName: fileName)
    }

    func isValidPDF(at url: URL) -> Bool {
        guard url.pathExtension.lowercased() == "pdf" else {
            return false
        }

        if let resourceValues = try? url.resourceValues(forKeys: [.contentTypeKey]),
           let contentType = resourceValues.contentType {
            return contentType.conforms(to: UTType.pdf)
        }

        let accessGranted = url.startAccessingSecurityScopedResource()
        defer {
            if accessGranted {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let document = PDFDocument(url: url)
        return document != nil
    }

    func getPDFInfo(from url: URL) throws -> PDFDocumentInfo {
        guard isValidPDF(at: url) else {
            throw MindscribeError.pdfReadingFailed
        }

        let accessGranted = url.startAccessingSecurityScopedResource()
        defer {
            if accessGranted {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard let pdfDocument = PDFDocument(url: url) else {
            throw MindscribeError.pdfReadingFailed
        }

        let fileSize = try getFileSize(at: url)
        let attributes = pdfDocument.documentAttributes

        return PDFDocumentInfo(
            fileName: url.lastPathComponent,
            pageCount: pdfDocument.pageCount,
            fileSize: fileSize,
            title: attributes?[PDFDocumentAttribute.titleAttribute] as? String,
            author: attributes?[PDFDocumentAttribute.authorAttribute] as? String,
            creationDate: attributes?[PDFDocumentAttribute.creationDateAttribute] as? Date,
            isEncrypted: pdfDocument.isEncrypted
        )
    }

    private func extractTextFromAllPages(document: PDFDocument) async -> String {
        var extractedText = ""
        let pageCount = document.pageCount

        for pageIndex in 0..<pageCount {
            autoreleasepool {
                if let page = document.page(at: pageIndex) {
                    let pageText = page.string ?? ""
                    if !pageText.isEmpty {
                        extractedText += pageText
                        extractedText += "\n\n"
                    }
                }
            }

            if pageIndex % 10 == 0 {
                await Task.yield()
            }
        }

        return extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func getFileSize(at url: URL) throws -> Int64 {
        let resourceValues = try url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(resourceValues.fileSize ?? 0)
    }

    private func copyToTemporaryLocation(from sourceURL: URL) async throws -> URL {
        let tempDirectory = FileManager.default.temporaryDirectory
        let tempFileName = UUID().uuidString + "_" + sourceURL.lastPathComponent
        let tempURL = tempDirectory.appendingPathComponent(tempFileName)

        print("📁 DEBUG: Copying file from \(sourceURL.path) to \(tempURL.path)")

        try FileManager.default.copyItem(at: sourceURL, to: tempURL)

        print("📁 DEBUG: File copied successfully")
        return tempURL
    }

    static func isSupported(contentType: UTType) -> Bool {
        return contentType.conforms(to: UTType.pdf)
    }

    static func supportedDocumentTypes() -> [UTType] {
        return [UTType.pdf]
    }
}