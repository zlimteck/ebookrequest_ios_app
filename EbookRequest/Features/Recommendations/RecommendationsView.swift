import SwiftUI

struct RecommendationsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: RecommendationsViewModel?
    @State private var selectedRecommendation: BookRecommendation?
    @State private var requestQuery: String?
    @State private var isPresentingTrending = false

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
        .navigationTitle(AppSection.recommendations.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingTrending = true
                } label: {
                    Label("Tendances", systemImage: "chart.line.uptrend.xyaxis")
                }
            }
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await viewModel.regenerate() }
                    } label: {
                        if viewModel.isRegenerating {
                            ProgressView().tint(AppTheme.brand)
                        } else {
                            Label("Régénérer", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(!viewModel.canRegenerate)
                }
            }
        }
        .sheet(isPresented: $isPresentingTrending) {
            NavigationStack {
                TrendingView()
            }
        }
        .sheet(item: $selectedRecommendation) { recommendation in
            NavigationStack {
                RecommendationDetailView(recommendation: recommendation) {
                    requestQuery = "\(recommendation.title) \(recommendation.author)"
                    selectedRecommendation = nil
                }
            }
            .presentationDetents([.medium, .large])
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
                viewModel = RecommendationsViewModel(client: session.apiClient)
            }
            await viewModel?.loadIfNeeded()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: RecommendationsViewModel) -> some View {
        if viewModel.isLoading && viewModel.recommendations.isEmpty {
            ProgressView().tint(AppTheme.brand)
        } else if !viewModel.aiEnabled {
            ContentUnavailableView(
                "Recommandations IA désactivées",
                systemImage: "sparkles",
                description: Text("Cette fonctionnalité n'est pas activée sur votre serveur.")
            )
        } else if let errorMessage = viewModel.errorMessage, viewModel.recommendations.isEmpty {
            ContentUnavailableView(
                "Impossible de charger",
                systemImage: "exclamationmark.triangle",
                description: Text(errorMessage)
            )
        } else if viewModel.recommendations.isEmpty {
            ContentUnavailableView(
                "Aucune recommandation",
                systemImage: "sparkles",
                description: Text(viewModel.infoMessage ?? "Créez quelques demandes pour obtenir des suggestions personnalisées.")
            )
        } else {
            List {
                // A failed `regenerate()` (e.g. AI provider down) only ever lands here — with
                // existing recommendations still on screen — since the empty-state error view
                // above only triggers when the list is empty. Without this, that failure set
                // `errorMessage` but nothing ever displayed it.
                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusRed)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                ForEach(viewModel.recommendations) { recommendation in
                    // The card (padding included) lives inside the label with an explicit
                    // `contentShape`, otherwise only the text itself is tappable — the padding
                    // added outside the `Button` and any blank space in the row are dead zones.
                    Button {
                        selectedRecommendation = recommendation
                    } label: {
                        RecommendationRow(recommendation: recommendation)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .dashboardCard(cornerRadius: 16, padding: 12)
                            .contentShape(.rect(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                }

                Section {
                    infoBanner(viewModel)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await viewModel.load() }
        }
    }

    private func infoBanner(_ viewModel: RecommendationsViewModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let message = viewModel.infoMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            HStack {
                Image(systemName: "arrow.clockwise")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
                Text("\(viewModel.regenerationsRemaining)/\(viewModel.regenerationsMax) régénérations restantes cette semaine")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .dashboardCard(cornerRadius: 14, padding: 12)
    }

    private struct RequestQueryBox: Identifiable {
        let value: String
        var id: String { value }
    }
}

private struct RecommendationRow: View {
    let recommendation: BookRecommendation

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: recommendation.thumbnail?.secureImageURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "sparkles")
                        .foregroundStyle(AppTheme.textTertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 48, height: 66)
            .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 8))
            .clipShape(.rect(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 6) {
                Text(recommendation.genre)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .foregroundStyle(.white)
                    .background(Capsule().fill(AppTheme.brand))
                Text(recommendation.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(recommendation.author)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textTertiary)
        }
    }
}

private struct RecommendationDetailView: View {
    let recommendation: BookRecommendation
    var onRequest: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 16) {
                        AsyncImage(url: recommendation.thumbnail?.secureImageURL) { phase in
                            if let image = phase.image {
                                image.resizable().aspectRatio(contentMode: .fill)
                            } else {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(AppTheme.textTertiary)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(width: 80, height: 112)
                        .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 10))
                        .clipShape(.rect(cornerRadius: 10))

                        VStack(alignment: .leading, spacing: 6) {
                            Text(recommendation.genre)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .foregroundStyle(.white)
                                .background(Capsule().fill(AppTheme.brand))
                            Text(recommendation.title)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(recommendation.author)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Pourquoi ce livre ?")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(recommendation.reason)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .dashboardCard(cornerRadius: 16, padding: 14)

                    if let description = recommendation.description, description != recommendation.reason {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Résumé")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(description)
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .dashboardCard(cornerRadius: 16, padding: 14)
                    }

                    Button {
                        onRequest()
                    } label: {
                        Text("Demander ce livre").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                }
                .padding(20)
            }
        }
        .navigationTitle("Recommandation")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
    }
}
