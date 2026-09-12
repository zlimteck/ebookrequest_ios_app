import SwiftUI

struct ChatbotView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ChatbotViewModel?
    @FocusState private var isInputFocused: Bool

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    if viewModel.isLoadingStatus {
                        ProgressView().tint(AppTheme.brand)
                    } else if !viewModel.isAvailable {
                        unavailableView(viewModel)
                    } else {
                        content(viewModel)
                    }
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle("Assistant IA")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
            if let viewModel, let remaining = viewModel.remaining, viewModel.isAvailable {
                ToolbarItem(placement: .primaryAction) {
                    Text("\(remaining) msg restants")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = ChatbotViewModel(client: session.apiClient)
            }
            await viewModel?.loadStatus()
        }
    }

    @ViewBuilder
    private func unavailableView(_ viewModel: ChatbotViewModel) -> some View {
        ContentUnavailableView(
            "Assistant indisponible",
            systemImage: "sparkles",
            description: Text(unavailableMessage(for: viewModel.unavailableReason))
        )
    }

    private func unavailableMessage(for reason: String?) -> String {
        switch reason {
        case "no_ai":
            return "Aucun fournisseur IA n'est configuré côté serveur (Réglages admin → Connecteurs)."
        case "disabled":
            return "L'assistant n'est pas activé pour votre compte. Demandez à un administrateur de l'activer."
        default:
            return "L'assistant n'est pas disponible pour le moment."
        }
    }

    @ViewBuilder
    private func content(_ viewModel: ChatbotViewModel) -> some View {
        @Bindable var viewModel = viewModel

        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if viewModel.messages.isEmpty {
                            emptyState
                        }
                        ForEach(viewModel.messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }
                        if viewModel.isSending {
                            HStack {
                                ProgressView().tint(AppTheme.brand)
                                Spacer()
                            }
                        }
                    }
                    .padding(20)
                }
                .onChange(of: viewModel.messages) { _, _ in
                    if let lastID = viewModel.messages.last?.id {
                        withAnimation { proxy.scrollTo(lastID, anchor: .bottom) }
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusRed)
                    .padding(.horizontal, 20)
            }

            inputBar(viewModel)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Assistant EbookRequest", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.brand)
            Text("Demandez-lui de chercher un livre, de le demander, ou de vous résumer votre bibliothèque et vos statistiques.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    private func messageBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.role == .assistant { Spacer(minLength: 40) }
            Text(message.content)
                .font(.subheadline)
                .foregroundStyle(message.role == .user ? .white : AppTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    message.role == .user ? AnyShapeStyle(AppTheme.brand) : AnyShapeStyle(AppTheme.cardFill),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            if message.role == .user { Spacer(minLength: 40) }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }

    private func inputBar(_ viewModel: ChatbotViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return HStack(spacing: 10) {
            TextField("Écrire à l'assistant…", text: $viewModel.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .foregroundStyle(AppTheme.textPrimary)
                .focused($isInputFocused)
                .padding(10)
                .background(AppTheme.cardFill, in: .rect(cornerRadius: 14))

            Button {
                Task { await viewModel.send() }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(AppTheme.brand)
            }
            .disabled(viewModel.draft.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSending)
        }
        .padding(16)
    }
}
