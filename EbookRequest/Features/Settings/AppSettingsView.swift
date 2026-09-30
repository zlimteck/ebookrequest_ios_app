import SwiftUI

/// Everything about the *app itself* rather than the signed-in account — accent/text
/// theme and version info — kept in its own screen so `SettingsView` stays focused on
/// the user's account.
struct AppSettingsView: View {
    @Environment(SessionManager.self) private var session
    private var themeManager = ThemeManager.shared
    @State private var serverVersion: String?
    @State private var easterEggMessage: String?
    @State private var easterEggSymbol = "sparkles"
    @State private var easterEggTapCount = 0

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    appearanceSection
                    applicationSection
                }
                .padding(20)
            }

            if let easterEggMessage {
                easterEggBubble(easterEggMessage)
            }
        }
        .navigationTitle("Application")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.impact(weight: .light), trigger: easterEggTapCount)
        .task {
            if serverVersion == nil {
                serverVersion = try? await AppInfoService(client: session.apiClient).serverVersion()
            }
        }
    }

    // MARK: Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Apparence").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Luminosité").font(.caption).foregroundStyle(AppTheme.textSecondary)
                HStack(spacing: 10) {
                    ForEach(AppColorSchemeOption.all) { option in
                        colorSchemeSwatch(option)
                    }
                }
            }

            Divider().overlay(AppTheme.cardBorder)

            VStack(alignment: .leading, spacing: 8) {
                Text("Couleur d'accent").font(.caption).foregroundStyle(AppTheme.textSecondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56))], spacing: 12) {
                    ForEach(AppThemeOption.all) { theme in
                        themeSwatch(theme)
                    }
                }
                Text("Change aussi l'icône de l'app sur l'écran d'accueil.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            Divider().overlay(AppTheme.cardBorder)

            VStack(alignment: .leading, spacing: 8) {
                Text("Couleur du texte").font(.caption).foregroundStyle(AppTheme.textSecondary)
                HStack(spacing: 10) {
                    ForEach(AppTextTone.all) { tone in
                        textToneSwatch(tone)
                    }
                }
                if !themeManager.isDark {
                    Text("Uniquement appliqué en mode sombre.")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .opacity(themeManager.isDark ? 1 : 0.5)
            .disabled(!themeManager.isDark)
        }
        .dashboardCard()
    }

    private func colorSchemeSwatch(_ option: AppColorSchemeOption) -> some View {
        let isSelected = themeManager.colorSchemeOption.id == option.id
        return Button {
            themeManager.select(colorScheme: option)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: option.symbolName)
                    .font(.caption)
                Text(option.name)
                    .font(.caption)
            }
            .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? AnyShapeStyle(AppTheme.brand) : AnyShapeStyle(AppTheme.pillFill), in: .capsule)
            .overlay(Capsule().stroke(AppTheme.cardBorder, lineWidth: isSelected ? 0 : 1))
        }
        .buttonStyle(.plain)
    }

    private func themeSwatch(_ theme: AppThemeOption) -> some View {
        let isSelected = themeManager.current.id == theme.id
        return Button {
            themeManager.select(theme: theme)
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(theme.brand)
                    .frame(width: 40, height: 40)
                    .overlay {
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .overlay {
                        Circle().stroke(isSelected ? theme.brand : Color.clear, lineWidth: 2).padding(-3)
                    }
                Text(theme.name)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textTertiary)
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }

    private func textToneSwatch(_ tone: AppTextTone) -> some View {
        let isSelected = themeManager.textTone.id == tone.id
        return Button {
            themeManager.select(textTone: tone)
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(tone.primary)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(AppTheme.cardBorder, lineWidth: 1))
                Text(tone.name)
                    .font(.caption)
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isSelected ? AppTheme.pillFill : Color.clear))
            .overlay(Capsule().stroke(isSelected ? AppTheme.brand : AppTheme.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }

    // MARK: Application

    private var applicationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Informations").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)

            Button {
                triggerEasterEgg()
            } label: {
                infoRow("Version de l'app", value: appVersionString)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().overlay(AppTheme.cardBorder)
            infoRow("Version du serveur", value: serverVersion ?? "Inconnue")
            Divider().overlay(AppTheme.cardBorder)

            NavigationLink {
                ChangelogView()
            } label: {
                HStack {
                    Text("Nouveautés").foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .font(.subheadline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().overlay(AppTheme.cardBorder)

            NavigationLink {
                LegalDocumentView(kind: .terms)
            } label: {
                HStack {
                    Text("Conditions d'utilisation").foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .font(.subheadline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().overlay(AppTheme.cardBorder)

            NavigationLink {
                LegalDocumentView(kind: .privacy)
            } label: {
                HStack {
                    Text("Politique de confidentialité").foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .font(.subheadline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().overlay(AppTheme.cardBorder)

            NavigationLink {
                CreditsView()
            } label: {
                HStack {
                    Text("Crédits").foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .font(.subheadline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .dashboardCard()
    }

    private func infoRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(AppTheme.textSecondary)
            Spacer()
            Text(value).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline)
    }

    private var appVersionString: String {
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(shortVersion) (\(buildNumber))"
    }

    // MARK: Easter egg
    //
    // Styled like every other floating surface in the app — `.dashboardCard()`'s flat
    // `cardFill` tint, no material blur — and an SF Symbol rather than an emoji, since nothing
    // else in the app ever uses raw emoji glyphs in its UI.

    private static let easterEggJokes: [(symbol: String, text: String)] = [
        ("books.vertical", "Compilé avec du café, quelques regex douteuses, et beaucoup de patience."),
        ("ladybug", "Cette version contient au moins un bug. On ne sait juste pas encore lequel."),
        ("gearshape.2", "Aucune bibliothèque n'a été maltraitée durant le développement de cette app."),
        ("sparkles", "Bravo, vous avez trouvé l'easter egg. Ça débloque un succès, pas grand-chose d'autre."),
        ("iphone", "Testé sur au moins un iPhone. Le mien."),
        ("number", "42. C'est la réponse. La question reste un mystère."),
        ("party.popper", "Merci d'avoir cliqué. Ça ne sert à rien, mais ça fait plaisir."),
        ("antenna.radiowaves.left.and.right", "Cette app carbure aux requêtes HTTP et à l'huile de coude."),
    ]

    /// Ignores taps while a joke is already showing — without this, tapping repeatedly just
    /// restarted the dismiss timer on every tap and the bubble never stayed up long enough to
    /// actually read.
    private static let easterEggReportedDefaultsKey = "easterEggReportedToServer"

    private func triggerEasterEgg() {
        guard easterEggMessage == nil else { return }

        let joke = Self.easterEggJokes.randomElement() ?? Self.easterEggJokes[0]
        easterEggTapCount += 1
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            easterEggMessage = joke.text
            easterEggSymbol = joke.symbol
        }
        reportEasterEggIfNeeded()

        Task {
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            dismissEasterEgg()
        }
    }

    private func dismissEasterEgg() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            easterEggMessage = nil
        }
    }

    /// Fire-and-forget, once ever per device — the server endpoint is idempotent, but there's no
    /// reason to hit it on every subsequent tap of the same easter egg. A failed report (offline,
    /// server down) just retries next time the joke is triggered, since the flag is only set on
    /// success.
    private func reportEasterEggIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.easterEggReportedDefaultsKey) else { return }
        Task {
            do {
                try await UserService(client: session.apiClient).reportEasterEggUnlocked()
                UserDefaults.standard.set(true, forKey: Self.easterEggReportedDefaultsKey)
            } catch {
                // Silently retried on the next tap — this is a fun trophy, not something worth
                // surfacing an error banner for.
            }
        }
    }

    private func easterEggBubble(_ message: String) -> some View {
        VStack {
            Spacer()
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: easterEggSymbol)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 18)
                Text(message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .dashboardCard(cornerRadius: 18, padding: 14)
            // A plain `dashboardCard` sitting directly on top of scrolled content reads as a
            // stray extra row rather than something floating above the page — the shadow is
            // what actually separates it visually, since flat `cardFill` alone doesn't.
            .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
            .padding(.horizontal, 32)
            .padding(.bottom, 32)
            .onTapGesture { dismissEasterEgg() }
        }
        .ignoresSafeArea(.keyboard)
        .transition(.asymmetric(
            insertion: .scale(scale: 0.85, anchor: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
        .zIndex(1)
    }
}
