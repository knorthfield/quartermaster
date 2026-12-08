import Foundation
import Testing
@testable import Quartermaster

@MainActor
private func emptyDefaults() -> UserDefaults {
    let name = "PinsTests-\(UUID())"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@MainActor @Test func pinsStayAfterARestart() {
    let defaults = emptyDefaults()
    let pins = Pins(defaults: defaults)
    pins.pin(URL(fileURLWithPath: "/tmp/a"))
    pins.pin(URL(fileURLWithPath: "/tmp/a"))
    pins.pin(URL(fileURLWithPath: "/tmp/b"))
    pins.unpin(URL(fileURLWithPath: "/tmp/b"))
    #expect(Pins(defaults: defaults).folders.map(\.path) == ["/tmp/a"])
}

@MainActor @Test func aFilePinsTheFolderThatContainsIt() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appending(path: "note.txt")
    try Data().write(to: file)
    let pins = Pins(defaults: emptyDefaults())
    pins.pinFolder(of: file)
    pins.pinFolder(of: folder)
    #expect(pins.folders.map { $0.standardizedFileURL.path } == [folder.standardizedFileURL.path])
}
