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

    @ObservationIgnored private let query = NSMetadataQuery()
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    /// Spotlight also finds files of other apps in the user's Library. They are not the user's files.
    @ObservationIgnored private let libraryFolder = FileManager.default.homeDirectoryForCurrentUser.path + "/Library/"

    /// - Parameter newestFirstBy: the date attribute that puts the results in order.
    /// The scope is the home folder as a whole. A list of its folders makes macOS ask for access to each
    /// of them at the start, and the app stops until the user answers.
    init(predicate: NSPredicate, scopes: [Any] = [NSMetadataQueryUserHomeScope],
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
        var count = 0
        var size: Int64 = 0
        var found: [FileItem] = []
        for index in 0..<query.resultCount {
            guard let result = query.result(at: index) as? NSMetadataItem,
                  let path = result.value(forAttribute: NSMetadataItemPathKey) as? String,
                  !path.hasPrefix(libraryFolder) else { continue }
            count += 1
            size += (result.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value ?? 0
            if found.count < itemLimit, let item = FileItem(result) { found.append(item) }
        }
        totalCount = count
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
