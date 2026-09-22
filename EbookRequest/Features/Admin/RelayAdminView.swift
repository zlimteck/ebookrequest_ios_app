import SwiftUI

struct RelayAdminView: View {
    @State private var viewModel = RelayAdminViewModel()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "d MMM yyyy, HH:mm"
        return formatter
    }()

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    credentialsCard

                    if let error = viewModel.errorMessage {
                        Text(error).font(.footnote).foregroundStyle(AppTheme.statusRed)
                    }

                    if viewModel.hasSavedCredentials {
                        if viewModel.isLoading && viewModel.pending.isEmpty && viewModel.active.isEmpty {
                            ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                        } else {
                            pendingCard
                            activeCard
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Gestion du relais push")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel.hasSavedCredentials { await viewModel.load() }
        }
    }

    private var credentialsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Accès admin du relais", systemImage: "key")
            Text("L'URL du relais et son ADMIN_SECRET (.env côté relais). Jamais transmis à ton propre serveur, seulement à ce relais.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)

            VStack(alignment: .leading, spacing: 6) {
                Text("URL du relais").font(.caption).foregroundStyle(AppTheme.textSecondary)
                TextField("https://push-relay.exemple.fr", text: $viewModel.relayURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Secret admin").font(.caption).foregroundStyle(AppTheme.textSecondary)
                SecureField(viewModel.hasSavedCredentials ? "Secret enregistré sur cet appareil" : "ADMIN_SECRET", text: $viewModel.adminSecret)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Button {
                viewModel.saveCredentials()
                Task { await viewModel.load() }
            } label: {
                Text("Enregistrer et charger").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.relayURL.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.adminSecret.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .dashboardCard()
    }

    private var pendingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("Demandes en attente", systemImage: "clock.badge.questionmark")
                Spacer()
                if viewModel.isLoading {
                    ProgressView().tint(AppTheme.brand)
                }
            }
            if viewModel.pending.isEmpty {
                Text("Aucune demande en attente.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            } else {
                ForEach(viewModel.pending) { request in
                    pendingRow(request)
                    if request.id != viewModel.pending.last?.id {
                        Divider().overlay(AppTheme.cardBorder)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    private func pendingRow(_ request: RelayPendingRequest) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(request.label ?? request.instanceId)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                if let domain = request.domain, !domain.isEmpty {
                    Text(domain).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
                if let requestedAt = request.requestedAt {
                    Text(formattedDate(requestedAt)).font(.caption2).foregroundStyle(AppTheme.textTertiary)
                }
            }

            if viewModel.actioningId == request.id {
                ProgressView().tint(AppTheme.brand)
            } else {
                HStack(spacing: 10) {
                    Button("Approuver") { Task { await viewModel.approve(request) } }
                        .tint(AppTheme.statusGreen)
                    Button("Rejeter", role: .destructive) { Task { await viewModel.reject(request) } }
                        .tint(AppTheme.statusRed)
                    Spacer()
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var activeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Instances actives", systemImage: "checkmark.seal")
            if viewModel.active.isEmpty {
                Text("Aucune instance active.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            } else {
                ForEach(viewModel.active) { instance in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(instance.label ?? instance.instanceId)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                        if let domain = instance.domain, !domain.isEmpty {
                            Text(domain).font(.caption).foregroundStyle(AppTheme.textSecondary)
                        }
                        if let approvedAt = instance.approvedAt {
                            Text("Approuvée le \(formattedDate(approvedAt))").font(.caption2).foregroundStyle(AppTheme.textTertiary)
                        }
                    }
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if instance.id != viewModel.active.last?.id {
                        Divider().overlay(AppTheme.cardBorder)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
            Text(title).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline.weight(.semibold))
    }

    private func formattedDate(_ raw: String) -> String {
        var formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: raw) {
            return Self.dateFormatter.string(from: date)
        }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: raw) {
            return Self.dateFormatter.string(from: date)
        }
        return raw
    }
}
