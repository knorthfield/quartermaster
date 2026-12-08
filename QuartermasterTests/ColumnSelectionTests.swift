import Foundation
import Testing
@testable import Quartermaster

/// A model that shows a new folder with `a/b/file.txt`, `c/` and `top.txt`.
@MainActor
private func modelWithFolders() throws -> (model: BrowserModel, root: URL) {
    let root = FileManager.default.temporaryDirectory.appending(path: "\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: root.appending(path: "a/b"), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: root.appending(path: "c"), withIntermediateDirectories: true)
    try Data("x".utf8).write(to: root.appending(path: "a/b/file.txt"))
    try Data("x".utf8).write(to: root.appending(path: "top.txt"))
    let model = BrowserModel()
    model.sidebarSelection = .folder(root)
    return (model, root)
}

@MainActor
private func url(_ name: String, inColumn index: Int, of model: BrowserModel) -> URL {
    model.columns[index].items.first { $0.url.lastPathComponent == name }!.url
}

@MainActor @Test func aSelectedFolderOpensAsTheNextColumn() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(model.columns.map(\.folder.lastPathComponent) == [root.lastPathComponent])

    model.select([url("a", inColumn: 0, of: model)], inColumn: 0)
    model.select([url("b", inColumn: 1, of: model)], inColumn: 1)

    #expect(model.columns.map(\.folder.lastPathComponent) == [root.lastPathComponent, "a", "b"])
    #expect(model.selection(inColumn: 0) == [url("a", inColumn: 0, of: model)])
    #expect(model.selection(inColumn: 2).isEmpty)
    #expect(model.selectedItems.map(\.name) == ["b"])
}

@MainActor @Test func aSelectedFileOpensNoColumn() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }

    model.select([url("top.txt", inColumn: 0, of: model)], inColumn: 0)

    #expect(model.columns.count == 1)
    #expect(model.selectedItems.map(\.name) == ["top.txt"])
}

@MainActor @Test func aSelectionInAnEarlierColumnRemovesTheColumnsAfterIt() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }
    model.select([url("a", inColumn: 0, of: model)], inColumn: 0)
    model.select([url("b", inColumn: 1, of: model)], inColumn: 1)

    model.select([url("a", inColumn: 0, of: model)], inColumn: 0)
    #expect(model.columns.map(\.folder.lastPathComponent) == [root.lastPathComponent, "a"])

    model.select([url("a", inColumn: 0, of: model), url("c", inColumn: 0, of: model)], inColumn: 0)
    #expect(model.columns.count == 1)
    #expect(model.selection.count == 2)
}

@MainActor @Test func aFolderInTheTrashLosesItsColumn() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = url("a", inColumn: 0, of: model)
    model.select([folder], inColumn: 0)

    try FileManager.default.removeItem(at: folder)
    model.refreshColumns()

    #expect(model.columns.count == 1)
    #expect(model.columns[0].items.map(\.name) == ["c", "top.txt"])
    #expect(model.selection.isEmpty)
}

@MainActor @Test func anOpenedFolderShowsItsItemsAndTheEnclosingFolderComesBack() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = url("a", inColumn: 0, of: model)
    #expect(!model.canShowEnclosingFolder)

    model.selection = [folder]
    model.open([folder])
    #expect(model.items.map(\.name) == ["b"])
    #expect(model.selection.isEmpty)

    model.showEnclosingFolder()
    #expect(model.items.map(\.name) == ["a", "c", "top.txt"])
    #expect(model.selection == [folder])
    #expect(model.columns.count == 1)
}

@MainActor @Test func backAndForwardGoToThePlacesThatTheWindowShowed() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }
    model.open([url("a", inColumn: 0, of: model)])
    model.open([url("b", inColumn: 1, of: model)])
    #expect(model.items.map(\.name) == ["file.txt"])
    #expect(!model.canGoForward)

    model.goBack()
    #expect(model.items.map(\.name) == ["b"])
    model.goBack()
    #expect(model.items.map(\.name) == ["a", "c", "top.txt"])

    model.goForward()
    #expect(model.items.map(\.name) == ["b"])

    model.sidebarSelection = .home
    #expect(!model.canGoForward)
    model.goBack()
    #expect(model.sidebarSelection == .folder(root))
    #expect(model.items.map(\.name) == ["b"])
}

@MainActor @Test func aFolderOfThePathBarShows() throws {
    let (model, root) = try modelWithFolders()
    defer { try? FileManager.default.removeItem(at: root) }
    model.open([url("a", inColumn: 0, of: model)])
    model.open([url("b", inColumn: 1, of: model)])

    model.showFolder(root.appending(path: "a"))
    #expect(model.items.map(\.name) == ["b"])

    model.showFolder(root.deletingLastPathComponent())
    #expect(model.sidebarSelection == .folder(root.deletingLastPathComponent()))
}

@Test func thePathBarHasTheFoldersFromTheDisk() {
    let folders = PathBar.folders(to: URL(fileURLWithPath: "/Users/someone/Documents", isDirectory: true))
    #expect(folders.map(\.path) == ["/", "/Users", "/Users/someone", "/Users/someone/Documents"])
}
