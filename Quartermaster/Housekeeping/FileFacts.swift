import Foundation
import UniformTypeIdentifiers

/// What the rules can ask about one file. Read from the disk, not from Spotlight, so a new file is correct immediately.
struct FileFacts: Equatable {
    var url: URL
    var type: UTType?
    var size: Int64 = 0
    var dateAdded = Date.distantPast
    var dateModified = Date.distantPast
    var whereFroms: [String] = []
    var isScreenshot = false
    var tags: [String] = []

    var name: String { url.lastPathComponent }
}

extension FileFacts {
    /// `nil` for a folder, a hidden item, or an item that cannot be read. A package such as an app is one item.
    init?(contentsOf url: URL) {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isPackageKey, .isHiddenKey, .contentTypeKey, .totalFileSizeKey, .addedToDirectoryDateKey,
            .creationDateKey, .contentModificationDateKey, .tagNamesKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys), values.isHidden != true,
              values.isDirectory != true || values.isPackage == true else { return nil }
        self.url = url
        type = values.contentType
        size = Int64(values.totalFileSize ?? 0)
        dateModified = values.contentModificationDate ?? .distantPast
        dateAdded = values.addedToDirectoryDate ?? values.creationDate ?? dateModified
        tags = values.tagNames ?? []
        whereFroms = Self.metadata("kMDItemWhereFroms", of: url) as? [String] ?? []
        isScreenshot = Self.metadata("kMDItemIsScreenCapture", of: url) as? Bool ?? false
    }

    /// macOS keeps these values in an extended attribute of the file, as a property list.
    private static func metadata(_ key: String, of url: URL) -> Any? {
        let name = "com.apple.metadata:" + key
        return url.withUnsafeFileSystemRepresentation { path -> Any? in
            let length = getxattr(path, name, nil, 0, 0, 0)
            guard length > 0 else { return nil }
            var data = Data(count: length)
            let read = data.withUnsafeMutableBytes { getxattr(path, name, $0.baseAddress, length, 0, 0) }
            guard read == length else { return nil }
            return try? PropertyListSerialization.propertyList(from: data, format: nil)
        }
    }

    func matches(_ conditions: HousekeepingRule.Conditions, now: Date) -> Bool {
        if conditions.isEmpty { return false }
        if let kinds = conditions.kinds, !kinds.isEmpty,
           !kinds.contains(where: { $0.matches(type: type, isScreenshot: isScreenshot) }) { return false }
        if let extensions = conditions.extensions, !extensions.isEmpty {
            let wanted = extensions.map { $0.lowercased().trimmingCharacters(in: ["."]) }
            if !wanted.contains(url.pathExtension.lowercased()) { return false }
        }
        if let text = conditions.nameContains, !text.isEmpty, !name.localizedCaseInsensitiveContains(text) { return false }
        if let days = conditions.olderThanDays, dateAdded > now.addingTimeInterval(-Double(days) * 86_400) { return false }
        if let megabytes = conditions.largerThanMB, Double(size) <= megabytes * 1_000_000 { return false }
        if let source = conditions.from, !source.isEmpty,
           !DownloadSource.isFrom(source, whereFroms: whereFroms) { return false }
        return true
    }
}
