import SwiftUI

/// Auto-shown once after an update — the same content as the full `ChangelogView` history,
/// but scoped to just the newest entry and presented as a dismissible sheet rather than
/// something the user has to go find in Réglages. `RootView` decides *whether* to present this
/// (comparing the installed version against the last one the user actually saw); this view only
/// renders the content once shown.
struct WhatsNewSheet: View {
    let entry: AppChangelogEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                DashboardBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Quoi de neuf")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Version \(entry.version) · \(entry.date)")
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(entry.highlights, id: \.self) { highlight in
                                HStack(alignment: .top, spacing: 10) {
                                    Circle()
                                        .fill(AppTheme.brand)
                                        .frame(width: 6, height: 6)
                                        .padding(.top, 7)
                                    Text(highlight)
                                        .font(.subheadline)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                        }
                        .dashboardCard()

                        Button {
                            dismiss()
                        } label: {
                            Text("Continuer").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.brand)
                        .controlSize(.large)
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}
