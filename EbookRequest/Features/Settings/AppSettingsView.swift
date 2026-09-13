import SwiftUI

/// Everything about the *app itself* rather than the signed-in account — accent/text
/// theme and version info — kept in its own screen so `SettingsView` stays focused on
/// the user's account.
struct AppSettingsView: View {
    @Environment(SessionManager.self) private var session
    private var themeManager = ThemeManager.shared
    @State private var serverVersion: String?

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
        }
        .navigationTitle("Application")
        .navigationBarTitleDisplayMode(.inline)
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

            infoRow("Version de l'app", value: appVersionString)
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
}
