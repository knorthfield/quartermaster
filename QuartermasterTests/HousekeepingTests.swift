import Foundation
import Testing
import UniformTypeIdentifiers
@testable import Quartermaster

private func makeFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "hk-\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

/// Makes a file that changed long ago, so the rules do not wait for it.
@discardableResult
private func makeFile(_ name: String, in folder: URL, bytes: Int = 10) throws -> URL {
    let url = folder.appending(path: name)
    try Data(repeating: 1, count: bytes).write(to: url)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: url.path)
    return url
}

private func names(in folder: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
}

// MARK: The rules file

@Test func rulesStayTheSameAfterAWriteAndARead() throws {
    let rules = HousekeepingRules(rules: [
        HousekeepingRule(name: "Screenshots", when: .init(kinds: [.screenshot], olderThanDays: 1), then: .moveTo("Screenshots/{year}-{month}")),
        HousekeepingRule(name: "Installers", enabled: false, when: .init(extensions: ["dmg"], largerThanMB: 1.5, from: "github"), then: .trash),
        HousekeepingRule(name: "Invoices", when: .init(nameContains: "invoice"), then: .addTag("Invoices")),
    ])
    #expect(try HousekeepingRules(data: rules.data()) == rules)
}

@Test func aFileWrittenByHandCanHaveCommentsAndNoEnabledKey() throws {
    let text = """
    {
      // My rules for Downloads.
      "version": 1,
      "rules": [
        { "name": "Trash old installers", "when": { "kinds": ["installer"], "olderThanDays": 30 }, "then": { "trash": true }, },
      ],
    }
    """
    let rules = try HousekeepingRules(data: Data(text.utf8))
    #expect(rules.rules == [HousekeepingRule(name: "Trash old installers", when: .init(kinds: [.installer], olderThanDays: 30), then: .trash)])
}

@Test func theVersionIsOptionalButANewerVersionIsRefused() throws {
    #expect(try HousekeepingRules(data: Data(#"{"rules": []}"#.utf8)) == HousekeepingRules())
    #expect(throws: (any Error).self) { try HousekeepingRules(data: Data(#"{"version": 2, "rules": []}"#.utf8)) }
}

@Test(arguments: [
    "not json",
    #"{"rules": [{"name": "x", "when": {"kinds": ["unicorn"]}, "then": {"trash": true}}]}"#,
    #"{"rules": [{"name": "x", "when": {}, "then": {"delete": true}}]}"#,
])
func aBadFileIsRefused(text: String) {
    #expect(throws: (any Error).self) { try HousekeepingRules(data: Data(text.utf8)) }
}

// MARK: Matching

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func facts(_ name: String, type: UTType? = nil, size: Int64 = 0, daysOld: Double = 0,
                   whereFroms: [String] = [], isScreenshot: Bool = false) -> FileFacts {
    FileFacts(url: URL(fileURLWithPath: "/tmp/\(name)"), type: type, size: size,
              dateAdded: now.addingTimeInterval(-daysOld * 86_400), whereFroms: whereFroms, isScreenshot: isScreenshot)
}

@Test func allTheConditionsThatAreSetMustBeTrue() {
    let conditions = HousekeepingRule.Conditions(kinds: [.pdf, .image], nameContains: "Invoice", olderThanDays: 7, largerThanMB: 1)
    #expect(facts("invoice-12.pdf", type: .pdf, size: 2_000_000, daysOld: 8).matches(conditions, now: now))
    #expect(facts("INVOICE.png", type: .png, size: 2_000_000, daysOld: 8).matches(conditions, now: now))
    #expect(!facts("invoice-12.pdf", type: .pdf, size: 2_000_000, daysOld: 6).matches(conditions, now: now))
    #expect(!facts("invoice-12.pdf", type: .pdf, size: 500_000, daysOld: 8).matches(conditions, now: now))
    #expect(!facts("report.pdf", type: .pdf, size: 2_000_000, daysOld: 8).matches(conditions, now: now))
    #expect(!facts("invoice.zip", type: .zip, size: 2_000_000, daysOld: 8).matches(conditions, now: now))
}

@Test func kindsExtensionsAndSources() {
    #expect(facts("a.dmg", type: .diskImage).matches(.init(kinds: [.installer]), now: now))
    #expect(facts("shot.png", type: .png, isScreenshot: true).matches(.init(kinds: [.screenshot]), now: now))
    #expect(!facts("photo.png", type: .png).matches(.init(kinds: [.screenshot]), now: now))
    #expect(facts("notes.txt", type: .plainText).matches(.init(kinds: [.document]), now: now))
    #expect(!facts("main.swift", type: .swiftSource).matches(.init(kinds: [.document]), now: now))
    #expect(facts("A.DMG").matches(.init(extensions: [".dmg", "pkg"]), now: now))
    #expect(!facts("a.zip").matches(.init(extensions: ["dmg"]), now: now))
    let fromGmail = facts("a.pdf", whereFroms: ["https://mail-attachment.googleusercontent.com/x", "https://mail.google.com/"])
    #expect(fromGmail.matches(.init(from: "Gmail"), now: now))
    #expect(!fromGmail.matches(.init(from: "github"), now: now))
    #expect(facts("a.zip", whereFroms: ["https://cdn.example.com/a.zip"]).matches(.init(from: "example.com"), now: now))
}

@Test func aRuleWithNoConditionMatchesNothing() {
    #expect(!facts("anything.txt").matches(.init(), now: now))
}

// MARK: Plan and apply

@Test func theFirstRuleThatMatchesIsTheOnlyOneThatActs() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    try makeFile("report.pdf", in: folder)
    try makeFile("song.mp3", in: folder)
    let rules = [
        HousekeepingRule(name: "PDFs", when: .init(extensions: ["pdf"]), then: .moveTo("Documents")),
        HousekeepingRule(name: "All reports", when: .init(nameContains: "report"), then: .trash),
        HousekeepingRule(name: "Off", enabled: false, when: .init(extensions: ["mp3"]), then: .trash),
    ]
    let plan = HousekeepingPlan(folder: folder, rules: rules)
    #expect(plan.actions.map(\.ruleName) == ["PDFs"])
    #expect(plan.actions.first?.kind == .move(toFolder: folder.appending(path: "Documents", directoryHint: .isDirectory)))
}

@Test func hiddenFilesFoldersPartialDownloadsAndNewFilesAreLeftAlone() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    try makeFile(".housekeeping.json", in: folder)
    try makeFile("movie.mp4.crdownload", in: folder)
    try FileManager.default.createDirectory(at: folder.appending(path: "a folder"), withIntermediateDirectories: true)
    try Data().write(to: folder.appending(path: "just arrived.txt"))
    try makeFile("old.txt", in: folder)
    let everything = [HousekeepingRule(name: "All", when: .init(olderThanDays: 0), then: .trash)]

    let plan = HousekeepingPlan(folder: folder, rules: everything, now: Date(timeIntervalSinceNow: 60))
    #expect(plan.actions.map(\.file.lastPathComponent) == ["just arrived.txt", "old.txt"])

    let planNow = HousekeepingPlan(folder: folder, rules: everything, now: Date())
    #expect(planNow.hasFilesToRetry)
    #expect(planNow.actions.map(\.file.lastPathComponent) == ["old.txt"])
}

@Test func aMoveFillsTheTokensAndNeverReplacesAFile() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = try makeFile("Report.PDF", in: folder)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let added = try #require(FileFacts(contentsOf: file)).dateAdded
    let year = calendar.component(.year, from: added)
    let month = String(format: "%02d", calendar.component(.month, from: added))
    let rules = [HousekeepingRule(name: "File", when: .init(extensions: ["pdf"]), then: .moveTo("Sorted/{year}-{month}/{extension}"))]
    let target = folder.appending(path: "Sorted/\(year)-\(month)/pdf", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    try makeFile("Report.PDF", in: target)

    let plan = HousekeepingPlan(folder: folder, rules: rules, calendar: calendar)
    #expect(plan.actions.map(\.kind) == [.move(toFolder: target)])
    let moved = try plan.actions[0].apply()

    #expect(moved?.lastPathComponent == "Report 2.PDF")
    #expect(names(in: target) == ["Report 2.PDF", "Report.PDF"])
    // The file left the folder, so the next run has nothing to do.
    #expect(HousekeepingPlan(folder: folder, rules: rules, calendar: calendar).actions.isEmpty)
}

@Test func aMoveIntoTheSameFolderIsNotAnAction() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    try makeFile("a.pdf", in: folder)
    let rules = [HousekeepingRule(name: "Loop", when: .init(extensions: ["pdf"]), then: .moveTo("."))]
    #expect(HousekeepingPlan(folder: folder, rules: rules).actions.isEmpty)
}

@Test func aTagIsAddedOnlyOnceAndThenALaterRuleCanAct() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = try makeFile("invoice.pdf", in: folder)
    let rules = [
        HousekeepingRule(name: "Tag", when: .init(nameContains: "invoice"), then: .addTag("Invoices")),
        HousekeepingRule(name: "File", when: .init(extensions: ["pdf"]), then: .moveTo("PDFs")),
    ]
    let first = HousekeepingPlan(folder: folder, rules: rules)
    #expect(first.actions.map(\.kind) == [.addTag("Invoices")])
    try first.actions[0].apply()
    #expect(try file.resourceValues(forKeys: [.tagNamesKey]).tagNames == ["Invoices"])
    #expect(HousekeepingPlan(folder: folder, rules: rules).actions.map(\.ruleName) == ["File"])
}

// MARK: Log and Undo

@MainActor @Test func undoPutsAMovedFileBackAndTheLogStays() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = try makeFile("a.pdf", in: folder)
    let logFile = folder.appending(path: "log/log.json")
    let log = HousekeepingLog(file: logFile)
    let action = PlannedAction(file: file, ruleName: "File", kind: .move(toFolder: folder.appending(path: "PDFs")))
    let moved = try action.apply()
    log.add(.init(date: .now, ruleName: "File", action: .moved, from: file, to: moved))

    let entry = try #require(HousekeepingLog(file: logFile).entries.first)
    #expect(log.canUndo(entry))
    try log.undo(entry)

    #expect(FileManager.default.fileExists(atPath: file.path))
    #expect(log.entries[0].isUndone)
    #expect(!log.canUndo(log.entries[0]))
}

@MainActor @Test func undoIsNotPossibleWhenTheOldPlaceIsTaken() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = try makeFile("a.pdf", in: folder)
    let log = HousekeepingLog(file: folder.appending(path: "log.json"))
    let moved = try PlannedAction(file: file, ruleName: "File", kind: .move(toFolder: folder.appending(path: "PDFs"))).apply()
    log.add(.init(date: .now, ruleName: "File", action: .moved, from: file, to: moved))
    try makeFile("a.pdf", in: folder)
    #expect(!log.canUndo(log.entries[0]))
}

// MARK: The service

@MainActor
private func makeHousekeeper(in folder: URL) -> Housekeeper {
    let name = "hk-\(UUID())"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return Housekeeper(defaults: defaults, log: HousekeepingLog(file: folder.appending(path: ".log/log.json")))
}

private let filePDFs = HousekeepingRules(rules: [
    HousekeepingRule(name: "PDFs", when: .init(extensions: ["pdf"]), then: .moveTo("PDFs")),
])

@MainActor @Test func aNewFolderGetsAnEmptyRulesFileAndRunsItsRulesAfterASave() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    try makeFile("a.pdf", in: folder)
    let housekeeper = makeHousekeeper(in: folder)

    try housekeeper.add(folder)
    let added = try #require(housekeeper.folders.first)
    #expect(housekeeper.status(of: added) == .active(HousekeepingRules()))
    #expect(FileManager.default.fileExists(atPath: folder.appending(path: "a.pdf").path))

    try housekeeper.save(filePDFs, for: added)
    #expect(names(in: folder.appending(path: "PDFs")) == ["a.pdf"])
    #expect(housekeeper.log.entries.map(\.action) == [.moved])
}

@MainActor @Test func aFolderThatLostItsRulesFileGetsANewEmptyOne() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let housekeeper = makeHousekeeper(in: folder)
    try housekeeper.add(folder)
    try housekeeper.save(filePDFs, for: #require(housekeeper.folders.first))
    try FileManager.default.removeItem(at: HousekeepingRules.fileURL(in: folder))
    #expect(!housekeeper.hasRulesFile(in: folder))

    try housekeeper.add(folder)
    #expect(housekeeper.folders.count == 1)
    #expect(housekeeper.hasRulesFile(in: folder))
    let current = try #require(housekeeper.folders.first)
    #expect(housekeeper.status(of: current) == .active(HousekeepingRules()))
}

@MainActor @Test func aRulesFileThatWasAlreadyInTheFolderDoesNothingUntilTheUserApprovesIt() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    try makeFile("a.pdf", in: folder)
    try filePDFs.data().write(to: HousekeepingRules.fileURL(in: folder))
    let housekeeper = makeHousekeeper(in: folder)

    try housekeeper.add(folder)
    let added = try #require(housekeeper.folders.first)
    housekeeper.run(added)
    #expect(housekeeper.status(of: added) == .needsReview(filePDFs))
    #expect(FileManager.default.fileExists(atPath: folder.appending(path: "a.pdf").path))

    housekeeper.approve(added)
    #expect(names(in: folder.appending(path: "PDFs")) == ["a.pdf"])
}

@MainActor @Test func aRulesFileThatChangedOutsideTheAppDoesNothing() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let housekeeper = makeHousekeeper(in: folder)
    try housekeeper.add(folder)
    let added = try #require(housekeeper.folders.first)
    try housekeeper.save(filePDFs, for: added)

    let trashAll = HousekeepingRules(rules: [HousekeepingRule(name: "Bad", when: .init(olderThanDays: 0), then: .trash)])
    try trashAll.data().write(to: HousekeepingRules.fileURL(in: folder))
    try makeFile("b.pdf", in: folder)
    housekeeper.runAll()

    #expect(housekeeper.status(of: housekeeper.folders[0]) == .needsReview(trashAll))
    #expect(FileManager.default.fileExists(atPath: folder.appending(path: "b.pdf").path))
}

@MainActor @Test func aBadRulesFileAndAPausedFolderDoNothing() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let housekeeper = makeHousekeeper(in: folder)
    try housekeeper.add(folder)
    try housekeeper.save(filePDFs, for: housekeeper.folders[0])
    housekeeper.setPaused(true, for: housekeeper.folders[0])
    try makeFile("a.pdf", in: folder)
    housekeeper.runAll()
    #expect(housekeeper.status(of: housekeeper.folders[0]) == .paused(filePDFs))
    #expect(FileManager.default.fileExists(atPath: folder.appending(path: "a.pdf").path))

    try Data("{ nonsense".utf8).write(to: HousekeepingRules.fileURL(in: folder))
    guard case .invalid = housekeeper.status(of: housekeeper.folders[0]) else {
        Issue.record("A bad file must give the invalid status")
        return
    }
}

@MainActor @Test func undoPutsTheFileBackAndPausesTheFolder() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    try makeFile("a.pdf", in: folder)
    let housekeeper = makeHousekeeper(in: folder)
    try housekeeper.add(folder)
    try housekeeper.save(filePDFs, for: housekeeper.folders[0])

    try housekeeper.undo(housekeeper.log.entries[0])
    housekeeper.runAll()

    #expect(housekeeper.folders[0].isPaused)
    #expect(FileManager.default.fileExists(atPath: folder.appending(path: "a.pdf").path))
}

@MainActor @Test func theFoldersStayAfterARestart() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let name = "hk-\(UUID())"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    let log = HousekeepingLog(file: folder.appending(path: ".log/log.json"))
    try Housekeeper(defaults: defaults, log: log).add(folder)
    #expect(Housekeeper(defaults: defaults, log: log).folders.map(\.url.lastPathComponent) == [folder.lastPathComponent])
}
