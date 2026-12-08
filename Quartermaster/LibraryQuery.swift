import Foundation

/// A live Spotlight query. `items` changes when files change on the disk.
@MainActor @Observable
final class LibraryQuery {
    /// The newest results, at most `itemLimit`.
    private(set) var items: [FileItem] = []
    /// The number of all results, also those above `itemLimit`.
    private(set) var totalCount = 0
    private(set) var isGathering = true

    static let itemLimit = 2000

    @ObservationIgnored private let query = NSMetadataQuery()
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private let libraryFolder = FileManager.default.homeDirectoryForCurrentUser.path + "/Library/"

    /// - Parameter newestFirstBy: the date attribute that puts the results in order.
    init(predicate: NSPredicate, scopes: [Any] = [NSMetadataQueryUserHomeScope],
         newestFirstBy dateAttribute: String = NSMetadataItemDateAddedKey) {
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

    func stop() {
        query.stop()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    private func readResults() {
        query.disableUpdates()
        defer { query.enableUpdates() }
        totalCount = query.resultCount
        var found: [FileItem] = []
        for index in 0..<query.resultCount where found.count < Self.itemLimit {
            guard let result = query.result(at: index) as? NSMetadataItem, let item = FileItem(result),
                  !item.url.path.hasPrefix(libraryFolder) else { continue }
            found.append(item)
        }
        items = found
        isGathering = false
    }
}
