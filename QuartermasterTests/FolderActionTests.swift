import Foundation
import Testing
@testable import Quartermaster

/// A model that shows a new folder with `a/`, `b/` and `top.txt`.
@MainActor
private func modelWithFolder() throws -> (model: BrowserModel, root: URL) {
    let root = FileManager.default.temporaryDirectory.appending(path: "\(UUID())", directoryHint: .isDirectory)
    for name in ["a", "b"] {
        try FileManager.default.createDirectory(at: root.appending(path: name), withIntermediateDirectories: true)
    }
    try Data("x".utf8).write(to: root.appending(path: "top.txt"))
    let model = BrowserModel()
    model.sidebarSelection = .folder(root)
    return (model, root)
}

@MainActor @Test func aNewFolderHasANameThatIsNotThereAndIsSelected() throws {
    let (model, root) = try modelWithFolder()
    defer { try? FileManager.default.removeItem(at: root) }

    model.newFolder()
    model.renameTarget = nil
    model.newFolder()

    #expect(model.items.map(\.name) == ["a", "b", "top.txt", "untitled folder", "untitled folder 2"])
    #expect(model.selectedItems.map(\.name) == ["untitled folder 2"])
    #expect(model.renameTarget?.lastPathComponent == "untitled folder 2")
}

@MainActor @Test func aRenamedItemHasTheNewNameAndStaysSelected() throws {
    let (model, root) = try modelWithFolder()
    defer { try? FileManager.default.removeItem(at: root) }

    model.rename(root.appending(path: "top.txt"), to: " notes.txt ")

    #expect(model.items.map(\.name) == ["a", "b", "notes.txt"])
    #expect(model.selectedItems.map(\.name) == ["notes.txt"])
    #expect(model.fileActionError == nil)
}

@MainActor @Test func aRenameDoesNotReplaceAnItem() throws {
    let (model, root) = try modelWithFolder()
    defer { try? FileManager.default.removeItem(at: root) }

    model.rename(root.appending(path: "top.txt"), to: "a")
    #expect(model.fileActionError != nil)

    model.fileActionError = nil
    model.rename(root.appending(path: "top.txt"), to: "x/y")
    #expect(model.fileActionError != nil)
    #expect(model.items.map(\.name) == ["a", "b", "top.txt"])
}

@MainActor @Test func droppedItemsMoveIntoTheFolder() throws {
    let (model, root) = try modelWithFolder()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appending(path: "a")

    model.move([root.appending(path: "top.txt"), root.appending(path: "b")], to: folder)

    #expect(model.items.map(\.name) == ["a"])
    #expect(FileItem.contents(of: folder).map(\.name) == ["b", "top.txt"])
}

@MainActor @Test func aFolderDoesNotMoveIntoItselfAndAnItemStaysInItsFolder() throws {
    let (model, root) = try modelWithFolder()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appending(path: "a")

    model.move([folder], to: folder)
    model.move([folder], to: root)
    model.move([root.appending(path: "top.txt")], to: root)

    #expect(model.items.map(\.name) == ["a", "b", "top.txt"])
    #expect(model.fileActionError == nil)
}

@MainActor @Test func withOptionTheItemsAreCopied() throws {
    let (model, root) = try modelWithFolder()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appending(path: "a")

    model.move([root.appending(path: "top.txt")], to: folder, copy: true)

    #expect(model.items.map(\.name) == ["a", "b", "top.txt"])
    #expect(FileItem.contents(of: folder).map(\.name) == ["top.txt"])
}
