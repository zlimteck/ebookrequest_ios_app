import SwiftUI

struct AddToReadingListView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AddToReadingListViewModel?
    var onAdded: (() -> Void)?

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    @Bindable var viewModel = viewModel
                    List {
                        if let errorMessage = viewModel.errorMessage {
                            Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                                .listRowBackground(Color.clear)
                        }
                        ForEach(viewModel.results) { book in
                            Button {
                                Task {
                                    if await viewModel.add(book) {
                                        onAdded?()
                                        dismiss()
                                    }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImage(url: book.volumeInfo.imageLinks?.thumbnail?.secureImageURL) { phase in
                                        if let image = phase.image {
                                            image.resizable().aspectRatio(contentMode: .fill)
                                        } else {
                                            Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        }
                                    }
                                    .frame(width: 40, height: 56)
                                    .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
                                    .clipShape(.rect(cornerRadius: 6))

                                    VStack(alignment: .leading) {
                                        Text(book.volumeInfo.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                                        Text(book.authorsText).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                                    }

                                    Spacer()
                                    if viewModel.isAdding {
                                        ProgressView().tint(AppTheme.brand)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .dashboardCard(cornerRadius: 14, padding: 10)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .disabled(viewModel.isAdding)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .overlay {
                        if viewModel.results.isEmpty && !viewModel.isSearching && !viewModel.query.isEmpty {
                            ContentUnavailableView.search(text: viewModel.query)
                        }
                    }
                    .searchable(text: $viewModel.query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre, auteur ou ISBN")
                    .onSubmit(of: .search) { Task { await viewModel.search() } }
                    .onChange(of: viewModel.query) { _, newQuery in
                        Task {
                            try? await Task.sleep(for: .milliseconds(400))
                            if viewModel.query == newQuery { await viewModel.search() }
                        }
                    }
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle("Ajouter un livre")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = AddToReadingListViewModel(client: session.apiClient)
            }
        }
    }
}
