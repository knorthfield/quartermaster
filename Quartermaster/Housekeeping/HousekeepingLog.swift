import Foundation

/// The record of what the rules did, with Undo. Kept in one small file.
@MainActor @Observable
final class HousekeepingLog {
    struct Entry: Codable, Identifiable, Equatable {
        enum Action: String, Codable {
            case moved, trashed, tagged
        }

        var id = UUID()
        var date: Date
        var ruleName: String
        var action: Action
        /// Where the file was.
        var from: URL
        /// Where the file is now. `nil` for a tag.
        var to: URL?
        var tag: String?
        var isUndone = false
    }

    /// The newest entry is first.
    private(set) var entries: [Entry] = []

    static let entryLimit = 500
    @ObservationIgnored private let file: URL

    init(file: URL = URL.applicationSupportDirectory.appending(path: "Quartermaster/housekeeping-log.json")) {
        self.file = file
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode([Entry].self, from: data) {
            entries = saved
        }
    }

    func add(_ entry: Entry) {
        entries.insert(entry, at: 0)
        entries = Array(entries.prefix(Self.entryLimit))
        save()
    }

    /// A file can go back only if it is still where the rule put it, and its old place is free.
    func canUndo(_ entry: Entry) -> Bool {
        guard !entry.isUndone else { return false }
        switch entry.action {
        case .tagged:
            return FileManager.default.fileExists(atPath: entry.from.path)
        case .moved, .trashed:
            guard let to = entry.to else { return false }
            return FileManager.default.fileExists(atPath: to.path) && !FileManager.default.fileExists(atPath: entry.from.path)
        }
    }

    func undo(_ entry: Entry) throws {
        guard canUndo(entry), let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        switch entry.action {
        case .tagged:
            let tags = (try? entry.from.resourceValues(forKeys: [.tagNamesKey]).tagNames) ?? []
            try (entry.from as NSURL).setResourceValue(tags.filter { $0 != entry.tag }, forKey: .tagNamesKey)
        case .moved, .trashed:
            try FileManager.default.moveItem(at: entry.to!, to: entry.from)
        }
        entries[index].isUndone = true
        save()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }
}
