import SwiftUI

struct DownloadsCacheView: View {
    @State private var viewModel = DownloadsCacheViewModel()
    @State private var showClearConfirmation = false

    private static let fileSizeFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    var body: some View {
        ZStack {
            DashboardBackground()

            List {
                summarySection

                if viewModel.files.isEmpty {
                    ContentUnavailableView(
                        "Aucun livre en cache",
                        systemImage: "arrow.down.circle",
                        description: Text("Les livres téléchargés depuis la Bibliothèque ou les Demandes s'affichent ici tant qu'ils restent sur l'appareil.")
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(groupedByDay(viewModel.files, date: \.downloadedAt), id: \.day) { group in
                        Section {
                            ForEach(group.items) { file in
                                fileRow(file)
                                    .dashboardCard(cornerRadius: 16, padding: 12)
                                    .listRowSeparator(.hidden)
                                    .listRowBackground(Color.clear)
                                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            viewModel.delete(file)
                                        } label: {
                                            // `Label` alone lays out icon+text side by side when the
                                            // row (and so the swipe button) is short, unlike the
                                            // taller rows in `ReadingLibraryView` where it stacks
                                            // vertically — forcing the same VStack here keeps both
                                            // swipe-to-delete buttons visually identical.
                                            VStack(spacing: 4) {
                                                Image(systemName: "trash")
                                                Text("Supprimer")
                                            }
                                        }
                                        .tint(AppTheme.statusRed)
                                    }
                            }
                        } header: {
                            Text(group.label)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textTertiary)
                                .textCase(nil)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Téléchargements")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Vider le cache des téléchargements ?", isPresented: $showClearConfirmation, titleVisibility: .visible) {
            Button("Vider", role: .destructive) {
                viewModel.clearAll()
            }
        } message: {
            Text("Les livres déjà téléchargés devront être retéléchargés pour être relus hors ligne.")
        }
        .task { viewModel.load() }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("Espace utilisé", systemImage: "internaldrive")
                Spacer()
                Text(Self.fileSizeFormatter.string(fromByteCount: viewModel.totalSize))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
            }

            if !viewModel.files.isEmpty {
                Button("Vider le cache", role: .destructive) {
                    showClearConfirmation = true
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
            }
        }
        .dashboardCard()
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
    }

    private func fileRow(_ file: DownloadsCache.File) -> some View {
        let metadata = DownloadsCache.metadata(for: file.requestId)
        return HStack(spacing: 12) {
            AsyncImage(url: metadata?.thumbnail.secureImageURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 32, height: 44)
            .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 4))
            .clipShape(.rect(cornerRadius: 4))

            Text(metadata?.title ?? file.name)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Text(Self.fileSizeFormatter.string(fromByteCount: file.size))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
            Text(title).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline.weight(.semibold))
    }

    // MARK: Day grouping — same approach as `NotificationsView`/`AdminLogsView`.

    private struct DayGroup<T> {
        let day: Date
        let label: String
        let items: [T]
    }

    private func groupedByDay<T>(_ items: [T], date: (T) -> Date) -> [DayGroup<T>] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: date($0)) }
        return grouped.keys.sorted(by: >).map { day in
            DayGroup(day: day, label: dayLabel(for: day), items: grouped[day] ?? [])
        }
    }

    private func dayLabel(for day: Date) -> String {
        guard day > .distantPast else { return "Date inconnue" }
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Aujourd'hui" }
        if calendar.isDateInYesterday(day) { return "Hier" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}
