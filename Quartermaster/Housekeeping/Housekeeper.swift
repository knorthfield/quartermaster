import CryptoKit
import Foundation

/// Runs the rules of the folders that the user turned on.
///
/// The rules are in a hidden file in each folder. This class keeps only the list of the folders,
/// and the hash of each rules file that the user saw. A rules file that changed outside the app
/// does nothing until the user approves it.
@MainActor @Observable
final class Housekeeper {
    static let shared = Housekeeper()

    struct Folder: Codable, Identifiable, Equatable {
        var path: String
        var isPaused = false
        /// The SHA-256 of the rules file that the user last saw. Empty: the user saw no rules file.
        var approvedHash = ""

        var id: String { path }
        var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    }

    enum Status: Equatable {
        case active(HousekeepingRules)
        case paused(HousekeepingRules)
        /// The rules file is not the one that the user approved.
        case needsReview(HousekeepingRules)
        case invalid(String)

        var rules: HousekeepingRules? {
            switch self {
            case .active(let rules), .paused(let rules), .needsReview(let rules): rules
            case .invalid: nil
            }
        }
    }

    private(set) var folders: [Folder] {
        didSet { defaults.set(try? JSONEncoder().encode(folders), forKey: Self.foldersKey) }
    }
    let log: HousekeepingLog
    /// Changes when a folder or its rules file changed on the disk, so the views read the status again.
    private(set) var diskRevision = 0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var watchers: [String: DispatchSourceFileSystemObject] = [:]
    @ObservationIgnored private var pendingRuns: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var hourlyTimer: Timer?
    @ObservationIgnored private var isStarted = false

    private static let foldersKey = "housekeepingFolders"
    /// The time after a change in a folder before the rules run, so a group of changes makes one run.
    static let quietSeconds = 2.0

    init(defaults: UserDefaults = .standard, log: HousekeepingLog = HousekeepingLog()) {
        self.defaults = defaults
        self.log = log
        folders = defaults.data(forKey: Self.foldersKey).flatMap { try? JSONDecoder().decode([Folder].self, from: $0) } ?? []
    }

    // MARK: Folders

    /// Turns a folder on. A folder with no rules file gets an empty one, also when the folder is on
    /// already. A rules file that is already there is not trusted: the user must read and approve it first.
    func add(_ url: URL) throws {
        let folder = URL(fileURLWithPath: url.path, isDirectory: true)
        let file = HousekeepingRules.fileURL(in: folder)
        let hadRulesFile = FileManager.default.fileExists(atPath: file.path)
        if !hadRulesFile { try HousekeepingRules().data().write(to: file) }
        if let existing = self.folder(at: folder) {
            if !hadRulesFile { update(existing) { $0.approvedHash = Self.hash(of: file) } }
            return
        }
        var added = Folder(path: folder.path)
        if !hadRulesFile { added.approvedHash = Self.hash(of: file) }
        folders.append(added)
        if isStarted { watch(added) }
    }

    /// The folder, if the user turned it on.
    func folder(at url: URL) -> Folder? {
        folders.first { $0.path == url.path }
    }

    func hasRulesFile(in folder: URL) -> Bool {
        // The views must ask again when a folder goes on or off, or changes on the disk.
        _ = (diskRevision, folders)
        return FileManager.default.fileExists(atPath: HousekeepingRules.fileURL(in: folder).path)
    }

    /// Turns a folder off. The rules file stays in the folder.
    func remove(_ folder: Folder) {
        folders.removeAll { $0.id == folder.id }
        watchers.removeValue(forKey: folder.path)?.cancel()
    }

    func setPaused(_ isPaused: Bool, for folder: Folder) {
        update(folder) { $0.isPaused = isPaused }
        if !isPaused { run(folder) }
    }

    /// The user read the rules that are in the file now.
    func approve(_ folder: Folder) {
        update(folder) { $0.approvedHash = Self.hash(of: HousekeepingRules.fileURL(in: folder.url)) }
        run(folder)
    }

    func save(_ rules: HousekeepingRules, for folder: Folder) throws {
        let file = HousekeepingRules.fileURL(in: folder.url)
        try rules.data().write(to: file, options: .atomic)
        update(folder) { $0.approvedHash = Self.hash(of: file) }
        run(folder)
    }

    func status(of folder: Folder) -> Status {
        _ = diskRevision
        let file = HousekeepingRules.fileURL(in: folder.url)
        let rules: HousekeepingRules
        do {
            rules = try HousekeepingRules(data: Data(contentsOf: file))
        } catch let error as DecodingError {
            return .invalid(Self.message(for: error))
        } catch {
            return .invalid("Quartermaster cannot read \(HousekeepingRules.fileName) in this folder.")
        }
        let current = folders.first { $0.id == folder.id } ?? folder
        if current.approvedHash != Self.hash(of: file) { return .needsReview(rules) }
        return current.isPaused ? .paused(rules) : .active(rules)
    }

    // MARK: Runs

    /// What a run would do now. Does nothing to the files.
    func preview(_ folder: Folder) -> HousekeepingPlan {
        HousekeepingPlan(folder: folder.url, rules: status(of: folder).rules?.rules ?? [])
    }

    /// Runs the rules, if the folder is on and its rules file is approved.
    func run(_ folder: Folder) {
        guard case .active(let rules) = status(of: folder) else { return }
        let plan = HousekeepingPlan(folder: folder.url, rules: rules.rules)
        for action in plan.actions {
            let result: URL?
            do { result = try action.apply() } catch { continue }
            switch action.kind {
            case .move: log.add(.init(date: .now, ruleName: action.ruleName, action: .moved, from: action.file, to: result))
            case .trash: log.add(.init(date: .now, ruleName: action.ruleName, action: .trashed, from: action.file, to: result))
            case .addTag(let tag): log.add(.init(date: .now, ruleName: action.ruleName, action: .tagged, from: action.file, tag: tag))
            }
        }
        if plan.hasFilesToRetry { scheduleRun(of: folder, after: HousekeepingPlan.settleSeconds + 1) }
    }

    func runAll() {
        for folder in folders { run(folder) }
    }

    /// Puts a file back. The folder pauses, or its rule would move the file again immediately.
    func undo(_ entry: HousekeepingLog.Entry) throws {
        let parent = entry.from.deletingLastPathComponent().standardizedFileURL.path
        if let folder = folders.first(where: { $0.url.standardizedFileURL.path == parent }) {
            update(folder) { $0.isPaused = true }
        }
        try log.undo(entry)
    }

    /// Starts the automatic runs: at the start, when a folder changes, and each hour.
    /// The hourly run is for rules about the age of a file: no change in the folder tells the app that a file became old.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        folders.forEach(watch)
        hourlyTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.runAll() }
        }
        runAll()
    }

    private func watch(_ folder: Folder) {
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.diskRevision += 1
                self?.scheduleRun(of: folder, after: Self.quietSeconds)
            }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watchers[folder.path] = source
    }

    private func scheduleRun(of folder: Folder, after seconds: Double) {
        pendingRuns[folder.path]?.cancel()
        pendingRuns[folder.path] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, let current = self.folders.first(where: { $0.id == folder.id }) else { return }
            self.run(current)
        }
    }

    private func update(_ folder: Folder, _ change: (inout Folder) -> Void) {
        guard let index = folders.firstIndex(where: { $0.id == folder.id }) else { return }
        change(&folders[index])
        diskRevision += 1
    }

    private static func hash(of file: URL) -> String {
        guard let data = try? Data(contentsOf: file) else { return "" }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func message(for error: DecodingError) -> String {
        switch error {
        case .dataCorrupted(let context), .keyNotFound(_, let context), .typeMismatch(_, let context), .valueNotFound(_, let context):
            let place = context.codingPath.map(\.stringValue).joined(separator: " › ")
            return place.isEmpty ? context.debugDescription : "\(place): \(context.debugDescription)"
        @unknown default:
            return "The rules file is not correct."
        }
    }
}
