import SwiftUI

struct TrendingView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: TrendingViewModel?
    @State private var requestQuery: String?

    private struct RequestQueryBox: Identifiable {
        let value: String
        var id: String { value }
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    content(viewModel)
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle("Tendances du mois")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    categoryMenu(viewModel)
                }
            }
        }
        .sheet(item: Binding(
            get: { requestQuery.map(RequestQueryBox.init) },
            set: { requestQuery = $0?.value }
        )) { box in
            NavigationStack {
                NewRequestView(initialQuery: box.value)
            }
        }
        .task {
            if viewModel == nil {
                viewModel = TrendingViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    private func categoryMenu(_ viewModel: TrendingViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Catégorie", selection: $viewModel.category) {
                ForEach(TrendingCategory.allCases) { category in
                    Text(category.displayName).tag(category)
                }
            }
        } label: {
            Label("Catégorie", systemImage: "line.3.horizontal.decrease.circle")
        }
        .onChange(of: viewModel.category) { _, _ in
            Task { await viewModel.load() }
        }
    }

    @ViewBuilder
    private func content(_ viewModel: TrendingViewModel) -> some View {
        if viewModel.isLoading && viewModel.books.isEmpty {
            ProgressView().tint(AppTheme.brand)
        } else if let errorMessage = viewModel.errorMessage, viewModel.books.isEmpty {
            ContentUnavailableView(errorMessage, systemImage: "exclamationmark.triangle")
        } else if viewModel.books.isEmpty {
            ContentUnavailableView(
                "Aucune tendance",
                systemImage: "chart.line.uptrend.xyaxis",
                description: Text("Rien à afficher pour cette catégorie pour le moment.")
            )
        } else {
            List {
                ForEach(viewModel.books) { book in
                    trendingRow(book)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await viewModel.load() }
        }
    }

    private func trendingRow(_ book: TrendingBook) -> some View {
        Button {
            requestQuery = "\(book.title) \(book.author)"
        } label: {
            HStack(spacing: 12) {
                Text("#\(book.trendingRank)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 24)

                AsyncImage(url: book.thumbnail?.secureImageURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: 44, height: 60)
                .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
                .clipShape(.rect(cornerRadius: 6))

                VStack(alignment: .leading, spacing: 2) {
                    Text(book.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                    Text(book.author).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .dashboardCard(cornerRadius: 14, padding: 10)
            .contentShape(.rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
    }
}
