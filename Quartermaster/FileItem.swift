import Foundation
import UniformTypeIdentifiers

/// One file that Spotlight found.
struct FileItem: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let kind: String
    let size: Int64
    let dateAdded: Date
    let dateModified: Date
    let dateLastUsed: Date?
    let contentType: UTType?
    /// The addresses that the file was downloaded from. The page address is usually last.
    let whereFroms: [String]

    var id: URL { url }
}

extension FileItem {
    init?(_ item: NSMetadataItem) {
        guard let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { return nil }
        let url = URL(fileURLWithPath: path)
        self.url = url
        name = item.value(forAttribute: NSMetadataItemDisplayNameKey) as? String ?? url.lastPathComponent
        kind = item.value(forAttribute: NSMetadataItemKindKey) as? String ?? ""
        size = (item.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value ?? 0
        dateModified = item.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date ?? .distantPast
        dateAdded = item.value(forAttribute: NSMetadataItemDateAddedKey) as? Date ?? dateModified
        dateLastUsed = item.value(forAttribute: NSMetadataItemLastUsedDateKey) as? Date
        contentType = (item.value(forAttribute: NSMetadataItemContentTypeKey) as? String).flatMap { UTType($0) }
        whereFroms = item.value(forAttribute: NSMetadataItemWhereFromsKey) as? [String] ?? []
    }
}

extension Int {
    /// "1 file" or "2,345 files".
    var fileCount: String { self == 1 ? "1 file" : "\(formatted()) files" }
}
