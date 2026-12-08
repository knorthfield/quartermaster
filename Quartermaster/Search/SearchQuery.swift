import Foundation

/// A kind of file that a search can name.
enum SearchKind: String, CaseIterable, Sendable {
    case pdf, screenshot, image, video, audio, spreadsheet, presentation, document, zip, archive, installer, app

    var title: String {
        switch self {
        case .pdf: "PDFs"
        case .screenshot: "Screenshots"
        case .image: "Images"
        case .video: "Videos"
        case .audio: "Music"
        case .spreadsheet: "Spreadsheets"
        case .presentation: "Presentations"
        case .document: "Documents"
        case .zip: "Zips"
        case .archive: "Archives"
        case .installer: "Installers"
        case .app: "Apps"
        }
    }

    /// The words that name this kind. The parser also accepts each word with an "s".
    var words: [String] {
        switch self {
        case .pdf: ["pdf"]
        case .screenshot: ["screenshot", "screen shot"]
        case .image: ["image", "photo", "picture", "pic"]
        case .video: ["video", "movie"]
        case .audio: ["song", "music", "audio"]
        case .spreadsheet: ["spreadsheet"]
        case .presentation: ["presentation", "slide"]
        case .document: ["document", "doc"]
        case .zip: ["zip"]
        case .archive: ["archive"]
        case .installer: ["installer", "dmg", "pkg"]
        case .app: ["app", "application"]
        }
    }

    var predicate: NSPredicate {
        func tree(_ type: String) -> NSPredicate { NSPredicate(format: "kMDItemContentTypeTree == %@", type) }
        switch self {
        case .pdf: return tree("com.adobe.pdf")
        case .screenshot: return LibrarySection.screenshots.predicate
        case .image: return tree("public.image")
        case .video: return tree("public.movie")
        case .audio: return tree("public.audio")
        case .spreadsheet: return tree("public.spreadsheet")
        case .presentation: return tree("public.presentation")
        case .document: return LibrarySection.documents.predicate
        case .zip: return tree("public.zip-archive")
        case .archive: return tree("public.archive")
        case .installer:
            return NSPredicate.any([
                tree("public.disk-image"), tree("com.apple.installer-package-archive")])
        case .app: return tree("com.apple.application-bundle")
        }
    }
}

/// What the parser understood from the text of a search.
struct SearchQuery: Equatable, Sendable {
    enum Source: Equatable, Sendable {
        /// A site or app that the file was downloaded from.
        case download(name: String, hosts: [String])
        /// A camera or phone that made the file.
        case device(String)
    }

    var kinds: [SearchKind] = []
    var after: Date?
    var before: Date?
    var dateLabel: String?
    var minSize: Int64?
    var maxSize: Int64?
    var source: Source?
    /// The words that are left. Each must be in the name, the tags or the text of the file.
    var words: [String] = []

    var isEmpty: Bool { self == SearchQuery() }

    /// One short label for each part, to show the user how the text was read.
    var chips: [String] {
        var chips = kinds.map(\.title)
        if let dateLabel { chips.append(dateLabel) }
        if let minSize { chips.append("> " + minSize.formatted(.byteCount(style: .file))) }
        if let maxSize { chips.append("< " + maxSize.formatted(.byteCount(style: .file))) }
        switch source {
        case .download(let name, _): chips.append("From " + name)
        case .device(let name): chips.append("From " + name)
        case nil: break
        }
        return chips + words.map { "“\($0)”" }
    }

    /// `nil` if the query is empty.
    var predicate: NSPredicate? {
        var parts: [NSPredicate] = []
        if !kinds.isEmpty { parts.append(NSPredicate.any(kinds.map(\.predicate))) }
        if let after { parts.append(NSPredicate(format: "kMDItemContentCreationDate >= %@", after as NSDate)) }
        if let before { parts.append(NSPredicate(format: "kMDItemContentCreationDate < %@", before as NSDate)) }
        if let minSize { parts.append(NSPredicate(format: "kMDItemFSSize > %lld", minSize)) }
        if let maxSize { parts.append(NSPredicate(format: "kMDItemFSSize < %lld", maxSize)) }
        switch source {
        case .download(_, let hosts):
            parts.append(NSPredicate.any(hosts.map {
                NSPredicate(format: "kMDItemWhereFroms LIKE[c] %@", "*\($0)*")
            }))
        case .device(let name):
            parts.append(NSPredicate(format: "kMDItemAcquisitionModel LIKE[c] %@", "*\(name)*"))
        case nil: break
        }
        for word in words {
            parts.append(NSPredicate(
                format: "kMDItemDisplayName LIKE[cd] %@ OR kMDItemUserTags LIKE[cd] %@ OR kMDItemTextContent LIKE[cd] %@",
                "*\(word)*", word, "\(word)*"))
        }
        if parts.isEmpty { return nil }
        // Folders are results only when the user asked for words.
        parts.append(NSPredicate(format: "kMDItemContentTypeTree != 'public.folder'"))
        return NSPredicate.all(parts)
    }
}
