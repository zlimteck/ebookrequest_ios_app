import AppIntents
import WidgetKit

/// What a widget instance shows — chosen per-instance via the widget's own "Modifier le widget"
/// context menu (long-press → Edit Widget), not a global app setting. `.auto` is the default and
/// reproduces the widget's original behavior (completed books if any, else currently reading,
/// else an empty state) — the other three force one section regardless of what else is available,
/// for someone who specifically wants, say, only their reading progress on a Home Screen widget.
enum WidgetDisplayMode: String, AppEnum {
    case auto, pending, reading, completed

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Affichage"

    static let caseDisplayRepresentations: [WidgetDisplayMode: DisplayRepresentation] = [
        .auto: "Automatique",
        .pending: "Demandes en attente",
        .reading: "Lecture en cours",
        .completed: "Livres prêts à lire",
    ]
}

struct WidgetDisplayModeIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Affichage du widget"

    @Parameter(title: "Afficher", default: .auto)
    var mode: WidgetDisplayMode

    init() {}

    init(mode: WidgetDisplayMode) {
        self.mode = mode
    }
}
