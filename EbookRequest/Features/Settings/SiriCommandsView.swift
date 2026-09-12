import SwiftUI

/// Static reference list mirroring exactly what's registered in `EbookRequestShortcuts` —
/// update this alongside any change there so the two never drift apart.
struct SiriCommandsView: View {
    private struct Command: Identifiable {
        let id = UUID()
        let phrases: [String]
        let description: String
        let systemImage: String
    }

    private static let opensApp: [Command] = [
        Command(
            phrases: ["Voir mes demandes dans EbookRequest", "Mes demandes dans EbookRequest"],
            description: "Ouvre l'app sur l'onglet Demandes.",
            systemImage: "list.bullet.rectangle"
        ),
        Command(
            phrases: ["Nouvelle demande dans EbookRequest", "Crée une demande dans EbookRequest"],
            description: "Ouvre l'app sur le formulaire de nouvelle demande.",
            systemImage: "plus.circle"
        ),
        Command(
            phrases: ["Ouvre ma bibliothèque dans EbookRequest"],
            description: "Ouvre l'app sur la Bibliothèque.",
            systemImage: "books.vertical"
        ),
        Command(
            phrases: ["Mes notifications dans EbookRequest"],
            description: "Ouvre l'app sur les Notifications.",
            systemImage: "bell"
        ),
    ]

    private static let backgroundActions: [Command] = [
        Command(
            phrases: ["Nouvelle demande de livre dans EbookRequest", "Demande un livre dans EbookRequest"],
            description: "Demande le titre puis l'auteur, et crée la demande directement, sans ouvrir l'app.",
            systemImage: "text.book.closed"
        ),
        Command(
            phrases: ["Recherche sur Valentine dans EbookRequest", "Recherche sur Fourtoutici dans EbookRequest"],
            description: "Cherche directement le titre demandé sur la source choisie (pas Google Books), confirme le résultat trouvé à voix haute, puis télécharge, sans ouvrir l'app.",
            systemImage: "bolt.fill"
        ),
        Command(
            phrases: ["Parcourir un auteur sur Valentine dans EbookRequest", "Recherche un auteur sur Valentine dans EbookRequest"],
            description: "Cherche l'auteur sur Valentine, puis propose ses livres un par un jusqu'à ce que vous en choisissiez un à télécharger.",
            systemImage: "person.text.rectangle"
        ),
    ]

    var body: some View {
        ZStack {
            DashboardBackground()

            List {
                Section {
                    Text("Ces commandes fonctionnent avec « Dis Siri, » ou depuis l'app Raccourcis. La première utilisation demande d'activer les raccourcis EbookRequest.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                Section("Ouvrent l'app") {
                    ForEach(Self.opensApp) { command in
                        commandRow(command)
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                Section("Sans ouvrir l'app") {
                    ForEach(Self.backgroundActions) { command in
                        commandRow(command)
                    }
                }
                .listRowBackground(AppTheme.cardFill)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Commandes Siri")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func commandRow(_ command: Command) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: command.systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(AppTheme.brand)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(command.phrases, id: \.self) { phrase in
                    Text("« \(phrase) »")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                Text(command.description)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .padding(.vertical, 4)
    }
}
