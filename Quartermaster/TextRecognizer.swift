import AppKit
import PDFKit
import Vision

/// Reads the text in images and PDFs on this Mac, with Apple's Vision framework.
enum TextRecognizer {
    /// The text of an image or a PDF. Empty if the file has no text or is not an image or a PDF.
    static func text(in url: URL) async -> String {
        if let document = PDFDocument(url: url) {
            var pages: [String] = []
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { continue }
                let text = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                // A scanned page has no text of its own.
                pages.append(text.isEmpty ? await recognizedText(in: image(of: page)) : text)
            }
            return pages.filter { !$0.isEmpty }.joined(separator: "\n\n")
        }
        return await recognizedText { try await $0.perform(on: url) }
    }

    /// The files of `items` whose text contains all the words. Keeps the text of each file that it read,
    /// until the file changes.
    @MainActor static func items(in items: [FileItem], containing words: [String]) async -> [FileItem] {
        var matches: [FileItem] = []
        for item in items {
            if Task.isCancelled { return [] }
            let text: String
            if let cached = cache[item.url], cached.modified == item.dateModified {
                text = cached.text
            } else {
                text = await self.text(in: item.url).lowercased()
                cache[item.url] = (item.dateModified, text)
            }
            if words.allSatisfy({ text.contains($0.lowercased()) }) { matches.append(item) }
        }
        return matches
    }

    @MainActor private static var cache: [URL: (modified: Date, text: String)] = [:]

    private static func recognizedText(in image: CGImage?) async -> String {
        guard let image else { return "" }
        return await recognizedText { try await $0.perform(on: image) }
    }

    /// Uses the accurate model. On a Mac where that model cannot load (a virtual machine), uses the fast one.
    private static func recognizedText(
        _ perform: (RecognizeTextRequest) async throws -> [RecognizedTextObservation]
    ) async -> String {
        var request = RecognizeTextRequest()
        for level in [RecognizeTextRequest.RecognitionLevel.accurate, .fast] {
            request.recognitionLevel = level
            if let observations = try? await perform(request) {
                return observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
            }
        }
        return ""
    }

    private static func image(of page: PDFPage) -> CGImage? {
        let bounds = page.bounds(for: .mediaBox)
        let scale = 2.0
        let size = NSSize(width: bounds.width * scale, height: bounds.height * scale)
        return page.thumbnail(of: size, for: .mediaBox).cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}
