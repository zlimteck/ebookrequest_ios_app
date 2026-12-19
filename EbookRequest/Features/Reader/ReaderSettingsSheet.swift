import SwiftUI
import ReadiumNavigator

/// Reading preferences (theme, font size, line height, justification, typeface) — persisted
/// app-wide by `BookReaderViewModel.updatePreferences`/`ReaderPreferences.persist()`, applied
/// live to the navigator with no need to reopen the book. Only shown for EPUB/CBZ content (see
/// `BookNavigatorKind.supportsReadingPreferences`) — none of this applies to a fixed PDF page.
struct ReaderSettingsSheet: View {
    let viewModel: BookReaderViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                DashboardBackground()

                Form {
                    Section("Thème") {
                        Picker("Thème", selection: Binding(
                            get: { viewModel.preferences.theme },
                            set: { newValue in viewModel.updatePreferences { $0.theme = newValue } }
                        )) {
                            Text("Clair").tag(Theme.light)
                            Text("Sombre").tag(Theme.dark)
                            Text("Sépia").tag(Theme.sepia)
                        }
                        .pickerStyle(.segmented)
                    }
                    .listRowBackground(AppTheme.cardFill)

                    Section("Affichage") {
                        Toggle("Défilement continu", isOn: Binding(
                            get: { viewModel.preferences.scroll },
                            set: { newValue in viewModel.updatePreferences { $0.scroll = newValue } }
                        ))
                    }
                    .listRowBackground(AppTheme.cardFill)

                    Section {
                        Stepper(
                            "Taille : \(Int(viewModel.preferences.fontSize * 100))%",
                            value: Binding(
                                get: { viewModel.preferences.fontSize },
                                set: { newValue in viewModel.updatePreferences { $0.fontSize = newValue } }
                            ),
                            in: ReaderPreferences.fontSizeRange,
                            step: ReaderPreferences.fontSizeStep
                        )
                        Stepper(
                            "Interligne : \(String(format: "%.1f", viewModel.preferences.lineHeight))",
                            value: Binding(
                                get: { viewModel.preferences.lineHeight },
                                set: { newValue in viewModel.updatePreferences { $0.lineHeight = newValue } }
                            ),
                            in: ReaderPreferences.lineHeightRange,
                            step: ReaderPreferences.lineHeightStep
                        )
                        Toggle("Texte justifié", isOn: Binding(
                            get: { viewModel.preferences.justify },
                            set: { newValue in viewModel.updatePreferences { $0.justify = newValue } }
                        ))
                        Stepper(
                            "Marges : \(String(format: "%.1f", viewModel.preferences.pageMargins))",
                            value: Binding(
                                get: { viewModel.preferences.pageMargins },
                                set: { newValue in viewModel.updatePreferences { $0.pageMargins = newValue } }
                            ),
                            in: ReaderPreferences.pageMarginsRange,
                            step: ReaderPreferences.pageMarginsStep
                        )
                        Stepper(
                            "Espacement des mots : \(Int(viewModel.preferences.wordSpacing * 100))%",
                            value: Binding(
                                get: { viewModel.preferences.wordSpacing },
                                set: { newValue in viewModel.updatePreferences { $0.wordSpacing = newValue } }
                            ),
                            in: ReaderPreferences.spacingRange,
                            step: ReaderPreferences.spacingStep
                        )
                        Stepper(
                            "Espacement des lettres : \(Int(viewModel.preferences.letterSpacing * 100))%",
                            value: Binding(
                                get: { viewModel.preferences.letterSpacing },
                                set: { newValue in viewModel.updatePreferences { $0.letterSpacing = newValue } }
                            ),
                            in: ReaderPreferences.spacingRange,
                            step: ReaderPreferences.spacingStep
                        )
                    } header: {
                        HStack {
                            Text("Texte")
                            Spacer()
                            // Doesn't touch the theme — see `ReaderPreferences.resetTextSettings()`.
                            Button("Réinitialiser") {
                                viewModel.updatePreferences { $0.resetTextSettings() }
                            }
                            .font(.caption)
                            .textCase(nil)
                        }
                    }
                    .listRowBackground(AppTheme.cardFill)

                    Section("Police") {
                        Picker("Police", selection: Binding(
                            get: { viewModel.preferences.fontFamily },
                            set: { newValue in viewModel.updatePreferences { $0.fontFamily = newValue } }
                        )) {
                            Text("Police de l'éditeur").tag(FontFamily?.none)
                            Text("Serif").tag(FontFamily?.some(.serif))
                            Text("Sans-serif").tag(FontFamily?.some(.sansSerif))
                        }
                    }
                    .listRowBackground(AppTheme.cardFill)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Réglages de lecture")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}
