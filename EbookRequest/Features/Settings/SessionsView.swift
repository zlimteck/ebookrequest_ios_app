import SwiftUI

struct SessionsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: SessionsViewModel?
    @State private var isPresentingRevokeAllConfirm = false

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
        .navigationTitle("Sessions actives")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel, viewModel.sessions.contains(where: { !$0.isCurrent }) {
                ToolbarItem(placement: .primaryAction) {
                    Button(role: .destructive) {
                        isPresentingRevokeAllConfirm = true
                    } label: {
                        Text("Tout déconnecter")
                    }
                    .disabled(viewModel.isRevokingAll)
                }
            }
        }
        .confirmationDialog(
            "Déconnecter toutes les autres sessions ?",
            isPresented: $isPresentingRevokeAllConfirm,
            titleVisibility: .visible
        ) {
            Button("Déconnecter", role: .destructive) {
                Task { await viewModel?.revokeAll() }
            }
        } message: {
            Text("Les autres appareils connectés à votre compte devront se reconnecter. La session actuelle n'est pas affectée.")
        }
        .task {
            if viewModel == nil {
                viewModel = SessionsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: SessionsViewModel) -> some View {
        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.sessions.isEmpty && !viewModel.isLoading {
                ContentUnavailableView(
                    "Aucune session",
                    systemImage: "laptopcomputer.and.iphone",
                    description: Text("Vos appareils connectés apparaîtront ici.")
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            } else {
                ForEach(viewModel.sessions) { userSession in
                    sessionRow(userSession)
                        .dashboardCard(cornerRadius: 16, padding: 12)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        .swipeActions(edge: .trailing) {
                            if !userSession.isCurrent {
                                Button(role: .destructive) {
                                    Task { await viewModel.revoke(userSession) }
                                } label: {
                                    Label("Déconnecter", systemImage: "xmark.circle")
                                }
                                .tint(AppTheme.statusRed)
                            }
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    private func sessionRow(_ userSession: UserSession) -> some View {
        HStack(spacing: 14) {
            Image(systemName: deviceSymbol(for: userSession))
                .font(.title2)
                .foregroundStyle(AppTheme.brand)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\(userSession.browser) · \(userSession.os)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    if userSession.isCurrent {
                        Text("Actuelle")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .foregroundStyle(.white)
                            .background(Capsule().fill(AppTheme.statusGreen))
                    }
                }

                if let location = userSession.location {
                    Text(location)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                } else if let ip = userSession.ip {
                    Text(ip)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                if let lastActivity = userSession.lastActivity {
                    Text("Active \(lastActivity.formatted(.relative(presentation: .named)))")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }

            Spacer()
        }
    }

    private func deviceSymbol(for userSession: UserSession) -> String {
        // The server labels this app's own sessions as browser "EbookRequest", os "iOS vX.Y.Z"
        // (see the server-side UA special-case for the `EbookRequest-iOS/` prefix) — match on
        // the browser field first so it gets its own icon instead of falling through to the
        // generic "iOS" case (the `os` string there also carries a version suffix, which
        // wouldn't match a plain `"iOS"` case anyway).
        if userSession.browser == "EbookRequest" {
            return "apps.iphone"
        }
        switch userSession.os {
        case "iOS", "iPadOS": return "iphone"
        case "macOS": return "laptopcomputer"
        case "Android": return "candybarphone"
        case "Windows", "Linux": return "desktopcomputer"
        default: return "questionmark.circle"
        }
    }
}
