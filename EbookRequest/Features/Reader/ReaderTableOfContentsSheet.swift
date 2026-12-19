import SwiftUI
import ReadiumShared

/// Chapter list and bookmarks for the current publication, as two tabs of one sheet — grouping
/// them avoids a fifth toolbar button in `BookReaderView`, and "where was I going / where did I
/// mark" are the same kind of "jump somewhere in this book" action anyway.
struct ReaderTableOfContentsSheet: View {
    let viewModel: BookReaderViewModel
    let onSelect: () -> Void

    private enum Tab: String, CaseIterable {
        case chapters = "Chapitres"
        case bookmarks = "Signets"
    }

    @State private var tab: Tab = .chapters

    var body: some View {
        NavigationStack {
            ZStack {
                DashboardBackground()

                VStack(spacing: 0) {
                    if !viewModel.bookmarks.isEmpty {
                        Picker("", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .padding([.horizontal, .top])
                    }

                    switch tab {
                    case .chapters: chaptersList
                    case .bookmarks: bookmarksList
                    }
                }
            }
            .navigationTitle(viewModel.bookmarks.isEmpty ? "Table des matières" : tab.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer", action: onSelect)
                }
            }
        }
    }

    private var chaptersList: some View {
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

    private var bookmarksList: some View {
        Group {
            if viewModel.bookmarks.isEmpty {
                ContentUnavailableView(
                    "Aucun signet",
                    systemImage: "bookmark",
                    description: Text("Ajoute un signet avec le bouton dans la barre d'outils du lecteur.")
                )
            } else {
                List {
                    ForEach(viewModel.bookmarks) { bookmark in
                        Button {
                            guard let locator = bookmark.locator else { return }
                            viewModel.go(to: locator)
                            onSelect()
                        } label: {
                            Text(bookmark.label)
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for index in offsets { viewModel.removeBookmark(viewModel.bookmarks[index]) }
                    }
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }
}
