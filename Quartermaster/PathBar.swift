import SwiftUI

/// The folders from the disk to the folder that shows. A click on a folder goes there.
struct PathBar: View {
    let folder: URL
    let model: BrowserModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Self.folders(to: folder), id: \.self) { url in
                    if url.path != "/" {
                        Image(systemName: "chevron.right").font(.system(size: 8)).foregroundStyle(.tertiary)
                    }
                    Button { model.showFolder(url) } label: {
                        HStack(spacing: 4) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                .resizable()
                                .frame(width: 14, height: 14)
                            Text(FileManager.default.displayName(atPath: url.path))
                        }
                    }
                    .buttonStyle(.plain)
                    .fileDrop(into: url, model: model)
                }
            }
            .font(.caption)
            .padding(.horizontal, 10)
        }
        .frame(height: 24)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    /// The disk first, then each folder on the way to the folder, the folder last.
    static func folders(to folder: URL) -> [URL] {
        var folders = [folder.standardizedFileURL]
        while let first = folders.first, first.path != "/" {
            folders.insert(first.deletingLastPathComponent(), at: 0)
        }
        return folders
    }
}
