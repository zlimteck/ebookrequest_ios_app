import SwiftUI

/// Toolbar icon for opening a `MessageThreadView` — a small red dot when `unseenCount > 0`,
/// same "something needs your attention" convention as the admin menu badges.
struct DiscussionToolbarIcon: View {
    let unseenCount: Int

    var body: some View {
        // `Label(...).labelStyle(.iconOnly)`, not a bare `Image` — every sibling toolbar button
        // in this app (the pencil "Modifier", "Corriger les étagères"…) is `Label`-based and
        // picks up the ambient `.tint()` correctly with zero extra styling; a plain
        // `Image(systemName:)` does not reliably do the same in a Liquid Glass toolbar button,
        // which is what caused the color mismatch through two earlier attempts.
        // `ZStack` + `alignment`, not `.overlay(alignment:) { … }` with an offset — the latter
        // got clipped to invisible against `Label`'s own bounds (unlike the bare `Image` before
        // it, `Label` doesn't let an overlaid sibling render past its edge the same way).
        ZStack(alignment: .topTrailing) {
            Label("Discussion", systemImage: "bubble.left.and.bubble.right")
                .labelStyle(.iconOnly)
                .font(.system(size: 17, weight: .semibold))
            if unseenCount > 0 {
                Circle()
                    .fill(AppTheme.statusRed)
                    .frame(width: 8, height: 8)
                    .offset(x: 4, y: -4)
                    // The dot itself carries no accessible text — without this, VoiceOver
                    // announces "Discussion" with no indication anything is unread.
                    .accessibilityHidden(true)
            }
        }
        .accessibilityValue(unseenCount > 0 ? "\(unseenCount) message\(unseenCount > 1 ? "s" : "") non lu\(unseenCount > 1 ? "s" : "")" : "")
    }
}

/// Full-screen messaging-app-style thread, shared by `RequestDetailView` (user side) and
/// `AdminRequestDetailView` (admin side) — reached via a toolbar icon rather than embedded inline
/// in the request form, so it reads like a real conversation instead of one more form section.
/// Takes plain values/closures rather than a view model directly, since the two callers have
/// different concrete `@Observable` view model types with no shared protocol.
struct MessageThreadView: View {
    let comments: [RequestComment]
    @Binding var draft: String
    let isSending: Bool
    let errorMessage: String?
    /// Which side of the thread a comment renders on — the viewer's own messages go right,
    /// the other party's go left, same convention `RequestDetailView`/`AdminRequestDetailView`
    /// used before this became its own screen.
    let isMine: (RequestComment) -> Bool
    let onSend: () -> Void

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "d MMMM"
        return formatter
    }()

    /// "Aujourd'hui"/"Hier" like iMessage, falling back to a plain day/month for anything older.
    private func daySeparatorLabel(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Aujourd'hui" }
        if calendar.isDateInYesterday(date) { return "Hier" }
        return Self.dayFormatter.string(from: date)
    }

    /// One separator label inserted right before the first comment of each calendar day —
    /// computed once per render rather than baked into `comments` itself, since this is purely
    /// a display concern.
    private var rowsWithDaySeparators: [(separator: String?, comment: RequestComment)] {
        let calendar = Calendar.current
        var lastDay: Date?
        return comments.map { comment in
            let day = calendar.startOfDay(for: comment.createdAt)
            let separator = (day != lastDay) ? daySeparatorLabel(for: comment.createdAt) : nil
            lastDay = day
            return (separator, comment)
        }
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if comments.isEmpty {
                            Text("Aucun message pour l'instant.")
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textTertiary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        }
                        ForEach(rowsWithDaySeparators, id: \.comment.id) { row in
                            if let separator = row.separator {
                                daySeparator(separator)
                            }
                            bubble(row.comment).id(row.comment.id)
                        }
                        if let errorMessage {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(AppTheme.statusRed)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(16)
                }
                .onAppear {
                    if let lastId = comments.last?.id {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
                .onChange(of: comments.count) {
                    if let lastId = comments.last?.id {
                        withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                    }
                }
            }
        }
        .navigationTitle("Discussion")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            composer
        }
    }

    private func daySeparator(_ label: String) -> some View {
        Text(label)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.textTertiary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(AppTheme.cardFill, in: Capsule())
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }

    private func bubble(_ comment: RequestComment) -> some View {
        let mine = isMine(comment)
        return VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
            if !mine {
                Text(comment.role == .admin ? "Administrateur" : comment.author)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    .padding(.horizontal, 4)
            }
            Text(comment.text)
                .font(.subheadline)
                .foregroundStyle(mine ? .white : AppTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(mine ? AppTheme.brand : AppTheme.cardFill, in: .rect(cornerRadius: 18))
            Text(Self.timeFormatter.string(from: comment.createdAt))
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
                .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }

    /// Real Liquid Glass (iOS 26), not a manual `.ultraThinMaterial` fake — a flat material on
    /// this screen's very dark gradient background read as an opaque black bar instead of glass.
    /// Floating pill + circular send button, same composition as Messages, rather than one
    /// full-width backing bar behind them.
    private var composer: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                TextField("Votre message…", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular.interactive(), in: .capsule)

                if isSending {
                    ProgressView().tint(AppTheme.brand).frame(width: 36, height: 36)
                } else {
                    Button(action: onSend) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                    }
                    .glassEffect(.regular.tint(AppTheme.brand).interactive(), in: .circle)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}
