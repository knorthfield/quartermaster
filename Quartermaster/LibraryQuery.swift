import Foundation

/// A live Spotlight query. `items` changes when files change on the disk.
@MainActor @Observable
final class LibraryQuery {
    /// The newest results, at most `itemLimit`.
    private(set) var items: [FileItem] = []
    /// The number and the size of all results, also those above `itemLimit`.
    private(set) var totalCount = 0
    private(set) var totalSize: Int64 = 0
    private(set) var isGathering = true

    static let defaultItemLimit = 2000
    let itemLimit: Int

    /// The folders of the home folder, without `Library` and without hidden folders.
    nonisolated static var homeScopes: [Any] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folders = (try? FileManager.default.contentsOfDirectory(
            at: home, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        return folders.filter { $0.hasDirectoryPath && $0.lastPathComponent != "Library" }
    }

    @ObservationIgnored private let query = NSMetadataQuery()
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// - Parameter newestFirstBy: the date attribute that puts the results in order.
    init(predicate: NSPredicate, scopes: [Any] = LibraryQuery.homeScopes,
         newestFirstBy dateAttribute: String = NSMetadataItemDateAddedKey, itemLimit: Int = LibraryQuery.defaultItemLimit) {
        self.itemLimit = itemLimit
        query.predicate = predicate
        query.searchScopes = scopes
        query.sortDescriptors = [NSSortDescriptor(key: dateAttribute, ascending: false)]
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.readResults() }
            })
        }
        query.start()
    }

    isolated deinit { stop() }

    func stop() {
        query.stop()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    private func readResults() {
        query.disableUpdates()
        defer { query.enableUpdates() }
        totalCount = query.resultCount
        var size: Int64 = 0
        var found: [FileItem] = []
        for index in 0..<query.resultCount {
            size += (query.value(ofAttribute: NSMetadataItemFSSizeKey, forResultAt: index) as? NSNumber)?.int64Value ?? 0
            if found.count < itemLimit, let result = query.result(at: index) as? NSMetadataItem, let item = FileItem(result) {
                found.append(item)
            }
        }
        totalSize = size
        items = found
        isGathering = false
    }
}

extension NSPredicate {
    /// `NSMetadataQuery` throws an exception for a compound predicate with one part, thus one part stays as it is.
    static func any(_ parts: [NSPredicate]) -> NSPredicate {
        parts.count == 1 ? parts[0] : NSCompoundPredicate(orPredicateWithSubpredicates: parts)
    }

    static func all(_ parts: [NSPredicate]) -> NSPredicate {
        parts.count == 1 ? parts[0] : NSCompoundPredicate(andPredicateWithSubpredicates: parts)
    }
}
