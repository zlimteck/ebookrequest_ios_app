import SwiftUI
import ReadiumShared

/// Full-text search through the whole publication (`BookReaderViewModel.search(_:)`, backed by
/// Readium's own `SearchService` — not every publication has one, see
/// `BookReaderViewModel.isSearchable`). Tapping a result jumps the navigator straight there, the
/// same `Navigator.go(to:)` used by the table of contents and bookmarks.
struct BookSearchSheet: View {
    let viewModel: BookReaderViewModel
    let onSelect: () -> Void

    @State private var query = ""

    var body: some View {
        NavigationStack {
            ZStack {
                DashboardBackground()

                Group {
                    if viewModel.isSearching {
                        ProgressView().tint(AppTheme.brand)
                    } else if query.isEmpty {
                        ContentUnavailableView(
                            "Rechercher dans le livre",
                            systemImage: "magnifyingglass",
                            description: Text("Tape un mot ou une phrase, puis lance la recherche.")
                        )
                    } else if viewModel.searchResults.isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        List(Array(viewModel.searchResults.enumerated()), id: \.offset) { _, locator in
                            Button {
                                viewModel.go(to: locator)
                                onSelect()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    if let title = locator.title {
                                        Text(title)
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                    searchResultText(locator.text)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(AppTheme.cardFill)
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("Recherche")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Rechercher dans le livre")
            .onSubmit(of: .search) {
                viewModel.search(query)
            }
            .onChange(of: query) { _, newValue in
                if newValue.isEmpty { viewModel.clearSearch() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer", action: onSelect)
                }
            }
        }
    }

    /// `before`/`highlight`/`after` as one line, with the matched term picked out — embedding
    /// separately-styled `Text`s inside a `Text`'s own string interpolation keeps their styling,
    /// the non-deprecated replacement for concatenating `Text` values with `+`.
    @ViewBuilder
    private func searchResultText(_ text: Locator.Text) -> some View {
        Text("\(Text(text.before ?? ""))\(Text(text.highlight ?? "").foregroundColor(AppTheme.brand).fontWeight(.semibold))\(Text(text.after ?? ""))")
            .font(.subheadline)
            .foregroundStyle(AppTheme.textPrimary)
            .lineLimit(3)
    }
}
