import Foundation

/// Hand-maintained history of what changed in the *app itself*, version by version — not to be
/// confused with `Release` (the server's own GitHub release feed, admin-only). Add a new entry
/// at the top of `AppChangelogEntry.all` whenever a new version ships.
struct AppChangelogEntry: Identifiable {
    let version: String
    let date: String
    let highlights: [String]

    var id: String { version }
}

extension AppChangelogEntry {
    static let all: [AppChangelogEntry] = [
        AppChangelogEntry(
            version: "0.1.1",
            date: "Septembre 2026",
            highlights: [
                "Ajout de cet écran « Nouveautés »",
                "Correction : le popup de confirmation de téléchargement direct (Valentine, recherche par auteur) n'apparaissait qu'au retour en arrière",
                "Correction : chevron en double sur les résultats de recherche par auteur (Valentine)",
                "Correction : titres et séries tronqués dans les résultats de recherche",
                "Le rafraîchissement (tirer vers le bas) force une vraie revérification dans Admin > Mises à jour",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.0",
            date: "Septembre 2026",
            highlights: [
                "Connexion et création de passkey (Face ID), build Full uniquement",
                "Raccourcis Siri pour le téléchargement direct",
            ]
        ),
    ]
}
