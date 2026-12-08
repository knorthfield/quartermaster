import SwiftUI

/// One card for each clean-up rule that found files. A click opens the review of that rule.
struct CleanUpCards: View {
    let model: BrowserModel
    @State private var queries: [CleanUpRule: LibraryQuery] = [:]

    var body: some View {
        let found = CleanUpRule.allCases.filter { (queries[$0]?.totalCount ?? 0) > 0 }
        VStack(alignment: .leading, spacing: 8) {
            if found.isEmpty {
                Text(queries.values.contains { $0.isGathering } ? "Looking for files to clean up…" : "Nothing to clean up.")
                    .foregroundStyle(.secondary)
            } else {
                let total = found.reduce(Int64(0)) { $0 + (queries[$1]?.totalSize ?? 0) }
                Text("Clean Up: up to \(total.formatted(.byteCount(style: .file))) to free").font(.title3.bold())
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    ForEach(found) { rule in
                        Button { model.sidebarSelection = .cleanUpRule(rule) } label: { card(rule) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .onAppear {
            guard queries.isEmpty else { return }
            for rule in CleanUpRule.allCases {
                queries[rule] = LibraryQuery(predicate: rule.predicate(), scopes: rule.scopes, itemLimit: 0)
            }
        }
    }

    private func card(_ rule: CleanUpRule) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: rule.systemImage)
                .font(.title2)
                .foregroundStyle(rule.color)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(rule.title).font(.headline)
                Text("\((queries[rule]?.totalCount ?? 0).fileCount) · \((queries[rule]?.totalSize ?? 0).formatted(.byteCount(style: .file)))")
                    .font(.callout)
                Text(rule.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(rule.color.opacity(0.12), in: .rect(cornerRadius: 14))
        .contentShape(.rect)
    }
}

/// The bar above the files of one rule: how much space they use, and the buttons to move them to the Trash.
struct CleanUpReviewBar: View {
    let rule: CleanUpRule
    let model: BrowserModel
    @State private var isConfirmingAll = false

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Free up \((model.query?.totalSize ?? 0).formatted(.byteCount(style: .file)))").font(.headline)
                Text(rule.explanation).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Trash Selected") { model.moveToTrash(model.selection) }
                .disabled(model.selection.isEmpty)
            Button("Trash All", role: .destructive) { isConfirmingAll = true }
                .disabled(model.items.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
        .confirmationDialog("Move all \(model.items.count) files to the Trash?", isPresented: $isConfirmingAll) {
            Button("Move to Trash", role: .destructive) { model.moveToTrash(Set(model.items.map(\.id))) }
        } message: {
            Text("You can put them back from the Trash.")
        }
    }
}
