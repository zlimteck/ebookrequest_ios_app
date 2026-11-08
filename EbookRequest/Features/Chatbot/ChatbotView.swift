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
            if let viewModel, viewModel.isAvailable {
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 10) {
                        if viewModel.isUsingServer, let remaining = viewModel.remaining {
                            Text("\(remaining) msg restants")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        if viewModel.selectableEngines.count > 2 {
                            engineMenu(viewModel)
                        }
                    }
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

    private func engineMenu(_ viewModel: ChatbotViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Moteur", selection: $viewModel.engine) {
                ForEach(viewModel.selectableEngines) { engine in
                    Text(engine.displayName).tag(engine)
                }
            }
        } label: {
            Label("Moteur", systemImage: "cpu")
                .labelStyle(.iconOnly)
                .font(.system(size: 17, weight: .semibold))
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
                            emptyState(viewModel)
                        }
                        ForEach(viewModel.messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }
                        if viewModel.isSending && viewModel.messages.last?.role != .assistant {
                            HStack {
                                ProgressView().tint(AppTheme.brand)
                                Spacer()
                            }
                        }
                    }
                    .padding(20)
                }
                // Watching the whole `messages` array fired once per streamed chunk, each time
                // starting an animated scroll ("tried to update multiple times per frame"). A new
                // bubble scrolls with animation; growth of the last one just follows, unanimated.
                .onChange(of: viewModel.messages.count) { _, _ in
                    if let lastID = viewModel.messages.last?.id {
                        withAnimation { proxy.scrollTo(lastID, anchor: .bottom) }
                    }
                }
                .onChange(of: viewModel.messages.last?.content) { _, _ in
                    if let lastID = viewModel.messages.last?.id {
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { proxy.scrollTo(lastID, anchor: .bottom) }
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

    private static let suggestions = ["Où en sont mes demandes ?", "Quelles sont les tendances du mois ?", "Quelles sont les prochaines sorties ?", "Cherche « Dune »"]

    private func emptyState(_ viewModel: ChatbotViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Assistant EbookRequest", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.brand)
            Text("Demandez-lui de chercher un livre, de le demander, de gérer votre bibliothèque et vos auteurs suivis, ou de vous donner vos statistiques, les tendances et les prochaines sorties.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)

            FlowLayout(spacing: 8) {
                ForEach(Self.suggestions, id: \.self) { suggestion in
                    Button {
                        viewModel.draft = suggestion
                        Task { await viewModel.send() }
                    } label: {
                        Text(suggestion)
                            .font(.caption)
                            .foregroundStyle(AppTheme.brand)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(AppTheme.brand.opacity(0.15), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isSending)
                }
            }
            .padding(.top, 4)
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
