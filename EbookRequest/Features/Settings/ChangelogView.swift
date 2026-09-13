import SwiftUI

struct ChangelogView: View {
    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(AppChangelogEntry.all) { entry in
                        entryCard(entry)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Nouveautés")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func entryCard(_ entry: AppChangelogEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Version \(entry.version)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(entry.date)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(entry.highlights, id: \.self) { highlight in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(AppTheme.brand)
                            .frame(width: 5, height: 5)
                            .padding(.top, 6)
                        Text(highlight)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
        }
        .dashboardCard()
    }
}

#Preview {
    NavigationStack {
        ChangelogView()
    }
}
