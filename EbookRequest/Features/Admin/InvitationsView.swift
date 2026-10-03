import SwiftUI

struct InvitationsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: InvitationsViewModel?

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
        .navigationTitle("Invitations")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    invitationsTabMenu(viewModel)
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = InvitationsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: InvitationsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Group {
            switch viewModel.selectedTab {
            case .email:
                emailInvitationsList(viewModel)
            case .codes:
                invitationCodesList(viewModel)
            }
        }
        .onChange(of: viewModel.selectedTab) { _, _ in
            Task { await viewModel.load() }
        }
    }

    private func invitationsTabMenu(_ viewModel: InvitationsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Type", selection: $viewModel.selectedTab) {
                ForEach(InvitationsViewModel.Tab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
        } label: {
            Label("Filtrer", systemImage: "line.3.horizontal.decrease.circle")
        }
    }

    @ViewBuilder
    private func emailInvitationsList(_ viewModel: InvitationsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Email").font(.caption).foregroundStyle(AppTheme.textSecondary)
                    HStack(spacing: 10) {
                        TextField("email@exemple.fr", text: $viewModel.newEmail)
                            .foregroundStyle(AppTheme.textPrimary)
                            .textFieldStyle(.plain)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.emailAddress)
                        Button("Inviter") {
                            Task { await viewModel.sendInvitation() }
                        }
                        .tint(AppTheme.brand)
                        .disabled(viewModel.newEmail.isEmpty || viewModel.isSubmitting)
                    }
                }
                .dashboardCard()
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))

            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.invitations) { invitation in
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(invitation.email).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
                        Text("Expire le \(invitation.expiresAt.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    Spacer()
                    statusPill(invitation.status)
                }
                .dashboardCard(cornerRadius: 16, padding: 12)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        Task { await viewModel.cancel(invitation) }
                    } label: {
                        Label("Annuler", systemImage: "trash")
                    }
                    .tint(AppTheme.statusRed)
                    if invitation.status == .pending || invitation.status == .expired {
                        Button {
                            Task { await viewModel.resend(invitation) }
                        } label: {
                            Label("Renvoyer", systemImage: "arrow.clockwise")
                        }
                        .tint(AppTheme.statusBlue)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    private func statusPill(_ status: Invitation.Status) -> some View {
        let (text, color): (String, Color) = {
            switch status {
            case .pending: return ("En attente", AppTheme.statusOrange)
            case .accepted: return ("Acceptée", AppTheme.statusGreen)
            case .expired: return ("Expirée", AppTheme.textTertiary)
            case .canceled: return ("Annulée", AppTheme.statusRed)
            }
        }()
        return pillLabel(text, color: color)
    }

    @ViewBuilder
    private func invitationCodesList(_ viewModel: InvitationsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Nouveau code").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)

                    HStack {
                        Text("Utilisations max").foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        TextField("5", text: $viewModel.newCodeMaxUses)
                            .foregroundStyle(AppTheme.textPrimary)
                            .textFieldStyle(.plain)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 60)
                    }
                    HStack {
                        Text("Expire dans (jours)").foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        TextField("7", text: $viewModel.newCodeExpiresInDays)
                            .foregroundStyle(AppTheme.textPrimary)
                            .textFieldStyle(.plain)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 60)
                    }
                    Button {
                        Task { await viewModel.createCode() }
                    } label: {
                        Text("Générer un code").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSubmitting)
                }
                .dashboardCard()
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))

            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.codes) { code in
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(code.code).font(.system(.subheadline, design: .monospaced).weight(.medium)).foregroundStyle(AppTheme.textPrimary)
                        Text("\(code.usedCount)/\(code.maxUses > 0 ? "\(code.maxUses)" : "∞") utilisations")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    Spacer()
                    codeBadge(code)
                }
                .dashboardCard(cornerRadius: 16, padding: 12)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        Task { await viewModel.deleteCode(code) }
                    } label: {
                        Label("Supprimer", systemImage: "trash")
                    }
                    .tint(AppTheme.statusRed)
                    Button {
                        Task { await viewModel.toggleCode(code) }
                    } label: {
                        Label(code.isActive ? "Désactiver" : "Activer", systemImage: code.isActive ? "pause.circle" : "play.circle")
                    }
                    .tint(code.isActive ? AppTheme.statusOrange : AppTheme.statusGreen)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    @ViewBuilder
    private func codeBadge(_ code: InvitationCode) -> some View {
        if !code.isActive {
            pillLabel("Désactivé", color: AppTheme.textTertiary)
        } else if code.isExpired {
            pillLabel("Expiré", color: AppTheme.statusRed)
        } else if code.isExhausted {
            pillLabel("Épuisé", color: AppTheme.statusOrange)
        }
    }

    private func pillLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .foregroundStyle(.white)
            .background(Capsule().fill(color))
    }
}
