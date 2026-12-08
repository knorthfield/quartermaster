import SwiftUI

/// The window of the menu bar item: the last files that arrived in the Downloads folder.
struct RecentDownloadsMenu: View {
    @State private var query: LibraryQuery?
    @Environment(\.openSettings) private var openSettings

    private static let downloadCount = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Recent Downloads")
                .font(.headline)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            if let items = query?.items, !items.isEmpty {
                ForEach(items) { item in
                    DownloadRow(item: item)
                }
            } else {
                Text(query?.isGathering == false ? "No downloads" : "…")
                    .foregroundStyle(.secondary)
                    .padding(12)
            }
            Divider().padding(.vertical, 4)
            HStack {
                Button("Quick Search") { QuickSearchController.shared.show() }
                Button("Open Quartermaster") { NSWorkspace.shared.open(Bundle.main.bundleURL) }
                Spacer()
                Button("Settings", systemImage: "gearshape") { openSettings() }
                    .labelStyle(.iconOnly)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .frame(width: 340)
        .onAppear {
            guard query == nil else { return }
            let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            // The order is the time of arrival, not the time of the last change.
            query = LibraryQuery(predicate: LibrarySection.isFile, scopes: [downloads], itemLimit: Self.downloadCount)
        }
    }
}

private struct DownloadRow: View {
    let item: FileItem
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            FileThumbnail(url: item.url, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).lineLimit(1)
                Text(item.dateAdded, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isHovered {
                Button("Show in Finder", systemImage: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([item.url])
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(isHovered ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onTapGesture { NSWorkspace.shared.open(item.url) }
        .draggable(item.url)
    }
}
