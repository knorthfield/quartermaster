import Foundation

/// What a run does to one file.
struct PlannedAction: Equatable, Identifiable {
    enum Kind: Equatable {
        /// The folder that the file moves into.
        case move(toFolder: URL)
        case trash
        case addTag(String)
    }

    let file: URL
    let ruleName: String
    let kind: Kind

    var id: URL { file }
}

/// What a run of the rules does in one folder. Preview and the real run use the same plan.
struct HousekeepingPlan: Equatable {
    var actions: [PlannedAction] = []
    /// A file changed a moment ago and is possibly not complete. Run again soon.
    var hasFilesToRetry = false

    /// Files that a browser is still downloading.
    static let partialDownloadExtensions: Set<String> = ["crdownload", "download", "part", "partial", "opdownload", "aria2", "tmp"]
    /// A file that changed less than this many seconds ago is left for the next run.
    static let settleSeconds = 5.0

    /// Looks at the files that are directly in the folder now. The first rule that matches a file is the only one that acts on it.
    init(folder: URL, rules: [HousekeepingRule], now: Date = Date(), calendar: Calendar = .current) {
        let active = rules.filter { $0.enabled && !$0.when.isEmpty }
        guard !active.isEmpty,
              let contents = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for url in contents.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard !Self.partialDownloadExtensions.contains(url.pathExtension.lowercased()),
                  let facts = FileFacts(contentsOf: url) else { continue }
            if now.timeIntervalSince(facts.dateModified) < Self.settleSeconds {
                hasFilesToRetry = true
                continue
            }
            for rule in active where facts.matches(rule.when, now: now) {
                if let kind = Self.action(of: rule, on: facts, in: folder, calendar: calendar) {
                    actions.append(PlannedAction(file: url, ruleName: rule.name, kind: kind))
                    break
                }
            }
        }
    }

    /// `nil` if the rule has nothing to do for this file. Then a later rule can act on the file.
    private static func action(of rule: HousekeepingRule, on facts: FileFacts, in folder: URL, calendar: Calendar) -> PlannedAction.Kind? {
        switch rule.then {
        case .trash:
            return .trash
        case .addTag(let tag):
            return tag.isEmpty || facts.tags.contains(tag) ? nil : .addTag(tag)
        case .moveTo(let template):
            let destination = destination(template, for: facts, in: folder, calendar: calendar)
            // A move into the same folder would do nothing, again and again.
            return destination.standardizedFileURL.path == folder.standardizedFileURL.path ? nil : .move(toFolder: destination)
        }
    }

    static func destination(_ template: String, for facts: FileFacts, in folder: URL, calendar: Calendar) -> URL {
        let date = calendar.dateComponents([.year, .month, .day], from: facts.dateAdded)
        let kind = SearchKind.allCases.first { $0.matches(type: facts.type, isScreenshot: facts.isScreenshot) }
        let tokens: [String: String] = [
            "year": String(format: "%04d", date.year ?? 0),
            "month": String(format: "%02d", date.month ?? 0),
            "day": String(format: "%02d", date.day ?? 0),
            "kind": kind?.title ?? "Other",
            "extension": facts.url.pathExtension.isEmpty ? "none" : facts.url.pathExtension.lowercased(),
            "source": DownloadSource.name(for: facts.whereFroms) ?? "Unknown",
        ]
        var path = template
        for (token, value) in tokens {
            // A value must not make more folders or leave the destination.
            let safe = value.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            path = path.replacingOccurrences(of: "{\(token)}", with: safe)
        }
        if path.hasPrefix("/") { return URL(fileURLWithPath: path, isDirectory: true) }
        if path.hasPrefix("~") { return URL(fileURLWithPath: NSString(string: path).expandingTildeInPath, isDirectory: true) }
        return folder.appending(path: path, directoryHint: .isDirectory)
    }
}

extension PlannedAction {
    /// Does the action. A move never replaces a file: the name gets a number. Gives the new place of the file, if it moved.
    @discardableResult
    func apply() throws -> URL? {
        switch kind {
        case .move(let folder):
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = Self.freeURL(for: file.lastPathComponent, in: folder)
            try FileManager.default.moveItem(at: file, to: destination)
            return destination
        case .trash:
            var trashed: NSURL?
            try FileManager.default.trashItem(at: file, resultingItemURL: &trashed)
            return trashed as URL?
        case .addTag(let tag):
            let current = (try? file.resourceValues(forKeys: [.tagNamesKey]).tagNames) ?? []
            try (file as NSURL).setResourceValue(current + [tag], forKey: .tagNamesKey)
            return nil
        }
    }

    /// "report.pdf", or "report 2.pdf" if that name is taken, and so on.
    static func freeURL(for name: String, in folder: URL) -> URL {
        let original = folder.appending(path: name)
        let base = original.deletingPathExtension().lastPathComponent
        let suffix = original.pathExtension.isEmpty ? "" : "." + original.pathExtension
        var candidate = original
        var number = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = folder.appending(path: "\(base) \(number)\(suffix)")
            number += 1
        }
        return candidate
    }
}
