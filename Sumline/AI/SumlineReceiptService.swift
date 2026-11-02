import Foundation
import FoundationModels
import PDFKit
import Vision
import AppKit

nonisolated enum SumlineReceiptError: LocalizedError, Equatable, Sendable {
    case unreadableDocument
    case noRecognizedText

    var errorDescription: String? {
        switch self {
        case .unreadableDocument: "The document cannot be read as an image or PDF."
        case .noRecognizedText: "No usable text was recognized in the document."
        }
    }
}

actor SumlineReceiptService {
    func extract(from url: URL) async throws -> SumlineReceipt {
        try Task.checkCancellation()
        let text = try recognizedText(from: url)
        let model = SystemLanguageModel.default
        guard model.supportsLocale(.current), model.isAvailable else {
            guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
                throw SumlineReceiptError.noRecognizedText
            }
            return SumlineReceipt(merchant: text.split(separator: "\n").first.map(String.init) ?? "Imported Document", currency: "", subtotal: nil, tax: nil, total: nil, items: [])
        }
        let session = LanguageModelSession(model: .default, instructions: "Extract receipt fields only from supplied local evidence. Unknown fields must be nil or empty. Do not invent monetary values.")
        let response: LanguageModelSession.Response<SumlineGeneratedReceipt>
        if url.pathExtension.lowercased() == "pdf" {
            response = try await session.respond(to: text, generating: SumlineGeneratedReceipt.self)
        } else {
            response = try await session.respond(generating: SumlineGeneratedReceipt.self) {
                "Extract this local receipt. OCR reference text follows:\n\(text)"
                Attachment(imageURL: url)
            }
        }
        try Task.checkCancellation()
        let receipt = response.content
        let merchant = receipt.merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        return SumlineReceipt(
            merchant: merchant.isEmpty ? (text.split(separator: "\n").first.map(String.init) ?? "Imported Document") : merchant,
            currency: receipt.currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            subtotal: finite(receipt.subtotal),
            tax: finite(receipt.tax),
            total: finite(receipt.total),
            items: receipt.items.compactMap { item in
                let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard name.isEmpty == false else { return nil }
                return .init(name: name, quantity: finite(item.quantity), unitPrice: finite(item.unitPrice), total: finite(item.total))
            }
        )
    }

    private func recognizedText(from url: URL) throws -> String {
        if url.pathExtension.lowercased() == "pdf" {
            guard let document = PDFDocument(url: url), document.pageCount > 0 else {
                throw SumlineReceiptError.unreadableDocument
            }
            var pages: [String] = []
            for index in 0..<document.pageCount {
                try Task.checkCancellation()
                guard let page = document.page(at: index) else { continue }
                let embedded = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if embedded.isEmpty == false {
                    pages.append(embedded)
                    continue
                }
                let thumbnail = page.thumbnail(of: NSSize(width: 2_000, height: 2_000), for: .mediaBox)
                var bounds = NSRect(origin: .zero, size: thumbnail.size)
                guard let image = thumbnail.cgImage(forProposedRect: &bounds, context: nil, hints: nil) else { continue }
                let recognized = try recognizedText(in: image)
                if recognized.isEmpty == false { pages.append(recognized) }
            }
            let text = pages.joined(separator: "\n")
            guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
                throw SumlineReceiptError.noRecognizedText
            }
            return text
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(url: url)
        do {
            try handler.perform([request])
        } catch {
            throw SumlineReceiptError.unreadableDocument
        }
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    private func recognizedText(in image: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    private func finite(_ value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return value
    }
}
