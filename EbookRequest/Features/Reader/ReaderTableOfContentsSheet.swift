import SwiftUI
import ReadiumShared

/// Chapter list for the current publication (`Publication.tableOfContents`, already flattened
/// with a nesting depth by `BookReaderViewModel.tableOfContents`) — tapping a row jumps the
/// navigator straight there via `Navigator.go(to:)`.
struct ReaderTableOfContentsSheet: View {
    let viewModel: BookReaderViewModel
    let onSelect: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                DashboardBackground()

                List(Array(viewModel.tableOfContents.enumerated()), id: \.offset) { _, entry in
                    let isCurrent = viewModel.isCurrentChapter(entry.link)
                    Button {
                        viewModel.jumpToChapter(entry.link)
                        onSelect()
                    } label: {
                        HStack {
                            Text(entry.link.title ?? entry.link.href)
                                .foregroundStyle(isCurrent ? AppTheme.brand : AppTheme.textPrimary)
                                .fontWeight(isCurrent ? .semibold : .regular)
                            if isCurrent {
                                Spacer()
                                Image(systemName: "book.fill")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.brand)
                            }
                        }
                        .padding(.leading, CGFloat(entry.depth) * 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Table des matières")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer", action: onSelect)
                }
            }
        }
    }
}
