import SwiftUI

@MainActor @Observable
final class DuplicatesModel {
    enum Kind: String, CaseIterable {
        case identical = "Identical Files"
        case similar = "Look-alike Photos"
    }

    var kind = Kind.identical {
        didSet { if kind != oldValue { scan() } }
    }
    private(set) var groups: [DuplicateGroup] = []
    private(set) var isScanning = false
    /// The part of the scan that is done, from 0 to 1.
    private(set) var progress = 0.0
    /// The file to keep in each group, where the user changed the suggestion.
    private var keepers: [String: URL] = [:]
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    /// Smaller files give little space back and make the scan slow.
    static let smallestFileBytes = 1_000_000
    static let photoLimit = 3000

    func keeper(of group: DuplicateGroup) -> URL { keepers[group.id] ?? group.files[0].url }

    func keep(_ url: URL, in group: DuplicateGroup) { keepers[group.id] = url }

    var bytesToFree: Int64 { groups.reduce(0) { $0 + $1.bytesToFree(keeping: keeper(of: $1)) } }

    func scan() {
        scanTask?.cancel()
        isScanning = true
        progress = 0
        groups = []
        keepers = [:]
        let kind = kind
        scanTask = Task {
            let query = kind == .identical
                ? LibraryQuery(predicate: NSPredicate.all([
                    NSPredicate(format: "kMDItemFSSize > %d", Self.smallestFileBytes), LibrarySection.isFile,
                    NSPredicate(format: "kMDItemContentTypeTree != 'com.apple.package'")]), itemLimit: .max)
                : LibraryQuery(predicate: LibrarySection.images.predicate, itemLimit: Self.photoLimit)
            while query.isGathering, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            let items = query.items
            query.stop()
            let report: @Sendable (Int, Int) -> Void = { [weak self] done, total in
                Task { @MainActor in self?.progress = Double(done) / Double(max(total, 1)) }
            }
            let work = Task.detached {
                kind == .identical
                    ? DuplicateFinder.identicalFiles(in: items, progress: report)
                    : await DuplicateFinder.similarPhotos(in: items, progress: report)
            }
            let found = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
            guard !Task.isCancelled else { return }
            groups = found
            isScanning = false
        }
    }

    /// Moves all files but the keeper of each group to the Trash.
    func trashDuplicates() {
        for group in groups {
            let keeper = keeper(of: group)
            for file in group.files where file.url != keeper {
                try? FileManager.default.trashItem(at: file.url, resultingItemURL: nil)
            }
        }
        groups = []
    }
}

struct DuplicatesView: View {
    @State private var model = DuplicatesModel()
    @State private var isConfirming = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text(model.groups.isEmpty ? "Duplicates" : "Free up \(model.bytesToFree.formatted(.byteCount(style: .file)))")
                        .font(.title2.bold())
                    Text(model.kind == .identical
                         ? "Files of 1 MB or more with the same content. One file of each group stays. Click a different file to keep that one."
                         : "Photos that look almost the same. One photo of each group stays. Click a different photo to keep that one.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Trash Duplicates", role: .destructive) { isConfirming = true }
                    .disabled(model.groups.isEmpty)
            }
            .padding(16)
            Picker("Kind", selection: $model.kind) {
                ForEach(DuplicatesModel.Kind.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            Divider()
            if model.isScanning {
                ProgressView("Comparing files…", value: model.progress)
                    .frame(maxWidth: 260, maxHeight: .infinity)
            } else if model.groups.isEmpty {
                ContentUnavailableView("No Duplicates", systemImage: "checkmark.circle").frame(maxHeight: .infinity)
            } else {
                List(model.groups) { group in
                    DuplicateGroupRow(group: group, model: model)
                }
            }
        }
        .navigationTitle("Duplicates")
        .onAppear { if model.groups.isEmpty { model.scan() } }
        .confirmationDialog("Move the duplicates to the Trash?", isPresented: $isConfirming) {
            Button("Move to Trash", role: .destructive) { model.trashDuplicates() }
        } message: {
            Text("You can put them back from the Trash.")
        }
    }
}

private struct DuplicateGroupRow: View {
    let group: DuplicateGroup
    let model: DuplicatesModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(group.files) { file in
                    let isKeeper = model.keeper(of: group) == file.url
                    VStack(spacing: 4) {
                        FileThumbnail(url: file.url, size: 84)
                            .opacity(isKeeper ? 1 : 0.55)
                        Text(isKeeper ? "Keep" : "Trash")
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(isKeeper ? Color.green.opacity(0.25) : Color.red.opacity(0.2), in: .capsule)
                        Text(file.name).font(.caption).lineLimit(1)
                        Text(file.url.deletingLastPathComponent().lastPathComponent)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(width: 120)
                    .contentShape(.rect)
                    .onTapGesture { model.keep(file.url, in: group) }
                    .help(file.url.path(percentEncoded: false))
                }
            }
            .padding(.vertical, 6)
        }
    }
}
