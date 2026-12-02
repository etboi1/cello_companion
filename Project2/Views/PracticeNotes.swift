import SwiftUI

// The Practice Journal (Firestore) isn't built yet (ticket 09), so the list
// shows sample Practice Notes. Login is real.

/// Notes tab root: shows the login screen until the user is logged in, then the
/// Practice Notes list.
struct PracticeNotes: View {
    @Environment(AccountService.self) private var accounts

    var body: some View {
        if let account = accounts.currentAccount {
            PracticeNotesList(account: account)
        } else {
            LoginView()
        }
    }
}

// MARK: - Practice Notes list

private struct PracticeNotesList: View {
    @EnvironmentObject private var router: Router
    @Environment(AccountService.self) private var accounts
    let account: Account

    @State private var logOutError: String?

    @State private var notes = SamplePracticeNotes.all
    @State private var width: CGFloat = 0
    @Environment(\.isWideLayout) private var isWide

    /// On wide screens the list keeps a readable width instead of stretching.
    private var listSideMargin: CGFloat {
        isWide ? max((width - 760) / 2, 32) : 0
    }

    /// Newest first, grouped under one header per day.
    private var days: [(day: Date, notes: [SamplePracticeNote])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: notes) { calendar.startOfDay(for: $0.createdAt) }
        return grouped
            .map { (day: $0.key, notes: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        Group {
            if notes.isEmpty {
                ContentUnavailableView(
                    "No Practice Notes",
                    systemImage: "note.text",
                    description: Text("Tap + to write about today's practice.")
                )
            } else {
                List {
                    ForEach(days, id: \.day) { group in
                        Section(group.day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())) {
                            ForEach(group.notes) { note in
                                Button {
                                    router.push(.practiceNote(note: note.id))
                                } label: {
                                    row(for: note)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .contentMargins(.horizontal, listSideMargin, for: .scrollContent)
                .environment(\.defaultMinListRowHeight, isWide ? 60 : 44)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Spacer()
                addButton
            }
            .padding(isWide ? 32 : 20)
        }
        .navigationTitle("Practice Notes")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                accountMenu
            }
        }
        .alert("Couldn't log out", isPresented: Binding(
            get: { logOutError != nil },
            set: { if !$0 { logOutError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(logOutError ?? "")
        }
    }

    private func row(for note: SamplePracticeNote) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(note.displayTitle)
                    .font(isWide ? .title3 : .body)
                    .foregroundStyle(Color.primary)
                if !note.recordings.isEmpty {
                    Label("\(note.recordings.count)", systemImage: "waveform")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("\(note.recordings.count) recordings")
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private var addButton: some View {
        Button {
            router.push(.practiceNote(note: SamplePracticeNotes.newNoteID))
        } label: {
            Image(systemName: "plus")
                .font((isWide ? Font.title : .title2).weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: isWide ? 72 : 60, height: isWide ? 72 : 60)
                .background(Color.accentColor, in: Circle())
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New Practice Note")
    }

    private var accountMenu: some View {
        Menu {
            Section {
                Button("Log Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive, action: logOut)
            } header: {
                Text(account.displayName.isEmpty ? account.email : "\(account.displayName)\n\(account.email)")
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Account")
    }

    private func logOut() {
        do {
            try accounts.logOut()
            router.popToRoot()
        } catch {
            logOutError = error.localizedDescription
        }
    }
}

// MARK: - Sample data (stand-in until the Practice Journal exists)

struct SamplePracticeNote: Identifiable, Hashable {
    let id: String
    var title: String
    var body: String
    var createdAt: Date
    var recordings: [SampleRecording]

    /// The title, or the time of day when there's no title.
    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? createdAt.formatted(date: .omitted, time: .shortened) : trimmed
    }
}

struct SampleRecording: Identifiable, Hashable {
    let id: String
    var title: String
    var durationSeconds: Double
}

enum SamplePracticeNotes {
    static let newNoteID = "new"

    static func note(id: String) -> SamplePracticeNote? {
        all.first { $0.id == id }
    }

    static let all: [SamplePracticeNote] = {
        let now = Date()
        func ago(days: Int, hours: Int) -> Date {
            now.addingTimeInterval(-Double(days) * 86_400 - Double(hours) * 3_600)
        }
        return [
            SamplePracticeNote(
                id: "1",
                title: "Bach Suite No. 1 Prelude",
                body: "Worked bars 1–22 slowly with the drone on G. String crossings in bar 5 still uneven.",
                createdAt: ago(days: 0, hours: 1),
                recordings: [
                    SampleRecording(id: "1a", title: "Recording 1", durationSeconds: 94),
                    SampleRecording(id: "1b", title: "Bars 1–22 at 72", durationSeconds: 151)
                ]
            ),
            SamplePracticeNote(
                id: "2",
                title: "",
                body: "Scales: C major three octaves, D minor. Shifting into thumb position felt better today.",
                createdAt: ago(days: 0, hours: 4),
                recordings: []
            ),
            SamplePracticeNote(
                id: "3",
                title: "Elgar excerpt",
                body: "Opening chords. Keep the bow close to the bridge.",
                createdAt: ago(days: 2, hours: 2),
                recordings: [SampleRecording(id: "3a", title: "Recording 1", durationSeconds: 63)]
            ),
            SamplePracticeNote(
                id: "4",
                title: "",
                body: "Long tones at 60 BPM with the metronome.",
                createdAt: ago(days: 5, hours: 0),
                recordings: []
            )
        ]
    }()
}

#Preview {
    NavigationStack { PracticeNotes() }
        .environmentObject(Router())
        .environment(AccountService.forPreview())
}
