import Foundation
import UniformTypeIdentifiers

/// One file or folder, from Spotlight or from the disk.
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
    /// A folder that opens as a column. A package such as an app is not a folder.
    var isFolder = false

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

    /// Reads the item from the disk. `nil` for an item that cannot be read.
    init?(contentsOf url: URL) {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isPackageKey, .localizedNameKey, .localizedTypeDescriptionKey, .contentTypeKey,
            .totalFileSizeKey, .addedToDirectoryDateKey, .creationDateKey, .contentModificationDateKey,
            .contentAccessDateKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        self.url = url
        name = values.localizedName ?? url.lastPathComponent
        kind = values.localizedTypeDescription ?? ""
        size = Int64(values.totalFileSize ?? 0)
        dateModified = values.contentModificationDate ?? .distantPast
        dateAdded = values.addedToDirectoryDate ?? values.creationDate ?? dateModified
        dateLastUsed = values.contentAccessDate
        contentType = values.contentType
        whereFroms = FileFacts.metadata("kMDItemWhereFroms", of: url) as? [String] ?? []
        isFolder = values.isDirectory == true && values.isPackage != true
    }

    /// The items in the folder, by name, without the hidden items. Empty for a folder that cannot be read.
    static func contents(of folder: URL) -> [FileItem] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return urls.compactMap { FileItem(contentsOf: $0) }
            .sorted(using: KeyPathComparator(\.name, comparator: .localizedStandard))
    }
}

extension Int {
    /// "1 file" or "2,345 files".
    var fileCount: String { self == 1 ? "1 file" : "\(formatted()) files" }
}
