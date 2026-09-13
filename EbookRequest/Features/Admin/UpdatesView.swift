import SwiftUI

struct UpdatesView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: UpdatesViewModel?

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
        .navigationTitle("Mises à jour")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = UpdatesViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: UpdatesViewModel) -> some View {
        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if let check = viewModel.updateCheck {
                updateCheckCard(check)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
            }

            ForEach(viewModel.releases) { release in
                releaseRow(release)
                    .dashboardCard(cornerRadius: 16, padding: 12)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load(forceUpdateCheck: true) }
    }

    private func updateCheckCard(_ check: UpdateCheckResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                check.updateAvailable ? "Mise à jour disponible" : "À jour",
                systemImage: check.updateAvailable ? "arrow.up.circle.fill" : "checkmark.circle.fill"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(check.updateAvailable ? AppTheme.statusOrange : AppTheme.statusGreen)

            Text("Version installée : \(check.currentVersion)")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            if check.updateAvailable {
                Text("Dernière version : \(check.latestVersion)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)

                if let urlString = check.releaseUrl, let url = URL(string: urlString) {
                    Link(destination: url) {
                        Label(check.releaseName ?? "Voir la release", systemImage: "arrow.up.right.square")
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.brand)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    private func releaseRow(_ release: Release) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(release.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                if release.prerelease {
                    Text("Pré-version")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .foregroundStyle(.white)
                        .background(Capsule().fill(AppTheme.statusOrange))
                }
                Spacer()
                if let publishedAt = release.publishedAt {
                    Text(publishedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }

            if !release.body.isEmpty {
                Text(release.body)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(4)
            }

            if let url = URL(string: release.url) {
                Link("Voir sur GitHub", destination: url)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.brand)
            }
        }
    }
}
