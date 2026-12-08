import SwiftUI

/// The dashboard: the total of each kind of file, and the newest files of some kinds.
struct HomeView: View {
    let model: BrowserModel
    @State private var queries: [LibrarySection: LibraryQuery] = [:]
    @State private var downloads: LibraryQuery?

    private static let shelves: [LibrarySection] = [.images, .videos, .music, .documents]
    private static let shelfLength = 12

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                    ForEach(LibrarySection.kinds) { section in
                        Button { model.sidebarSelection = .section(section) } label: {
                            KindCard(section: section, query: queries[section])
                        }
                        .buttonStyle(.plain)
                    }
                }
                CleanUpCards(model: model)
                let sources = DownloadSource.counts(in: downloads?.items ?? [])
                if !sources.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Downloaded From").font(.title3.bold())
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(sources.prefix(12), id: \.name) { source in
                                    Button("\(source.name)  \(source.count)") { model.showDownloads(from: source.name) }
                                        .buttonStyle(.bordered)
                                        .buttonBorderShape(.capsule)
                                }
                            }
                        }
                    }
                }
                ForEach(Self.shelves) { section in
                    if let items = queries[section]?.items, !items.isEmpty {
                        Shelf(section: section, items: items, model: model)
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("Home")
        .onAppear {
            guard queries.isEmpty else { return }
            downloads = LibraryQuery(predicate: LibrarySection.downloads.predicate)
            for section in LibrarySection.kinds {
                queries[section] = LibraryQuery(predicate: section.predicate, scopes: section.scopes, itemLimit: Self.shelfLength)
            }
        }
    }
}

private struct KindCard: View {
    let section: LibrarySection
    let query: LibraryQuery?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: section.systemImage)
                .font(.title)
                .foregroundStyle(section.color)
                .frame(height: 30)
            Text(section.title).font(.headline)
            Text(summary)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(section.color.opacity(0.12), in: .rect(cornerRadius: 14))
        .contentShape(.rect)
    }

    private var summary: String {
        guard let query, !query.isGathering else { return "…" }
        return "\(query.totalCount.fileCount) · \(query.totalSize.formatted(.byteCount(style: .file)))"
    }
}

private struct Shelf: View {
    let section: LibrarySection
    let items: [FileItem]
    let model: BrowserModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent \(section.title)").font(.title3.bold())
                Spacer()
                Button("See All") { model.sidebarSelection = .section(section) }
                    .buttonStyle(.link)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        VStack(spacing: 4) {
                            FileThumbnail(url: item.url, size: 96)
                            Text(item.name)
                                .font(.caption)
                                .lineLimit(1)
                                .frame(width: 96)
                        }
                        .onTapGesture(count: 2) { model.open([item.url]) }
                        .draggable(item.url)
                        .help(item.name)
                    }
                }
            }
        }
    }
}
