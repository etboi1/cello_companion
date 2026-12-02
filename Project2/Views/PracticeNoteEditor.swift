import SwiftUI

// Saves through the Practice Journal whenever the editor goes off screen (tap
// back, or opening the recorder); the journal discards a new Practice Note
// that's still blank. Recordings are still UI-only until ticket 11.

struct PracticeNoteEditor: View {
    /// The Practice Note as it was when opened (new ones are unsaved).
    let practiceNote: PracticeNote

    @EnvironmentObject private var router: Router
    @Environment(PracticeJournal.self) private var journal: PracticeJournal?

    @State private var title: String
    @State private var bodyText: String
    @State private var recordings: [SampleRecording] = []
    /// Not in the journal's list yet when opened.
    @State private var isNew = false
    /// Set once deleted, so leaving the editor doesn't save it again.
    @State private var isDeleted = false

    @State private var showingDeleteConfirmation = false
    @State private var playingRecordingID: SampleRecording.ID?
    @State private var renamingRecording: SampleRecording?
    @State private var renameText = ""
    @State private var trimmingRecording: SampleRecording?
    @FocusState private var focusedField: Field?
    @Environment(\.isWideLayout) private var isWide

    private enum Field { case title, body }

    init(practiceNote: PracticeNote) {
        self.practiceNote = practiceNote
        _title = State(initialValue: practiceNote.title)
        _bodyText = State(initialValue: practiceNote.body)
    }

    var body: some View {
        FillingScrollView(alignment: .top) { size in
            VStack(alignment: .leading, spacing: isWide ? 20 : 16) {
                Text(practiceNote.createdAt.formatted(date: .complete, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField("Title (optional)", text: $title, axis: .vertical)
                    .font((isWide ? Font.largeTitle : .title2).weight(.semibold))
                    .focused($focusedField, equals: .title)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .body }

                ZStack(alignment: .topLeading) {
                    if bodyText.isEmpty {
                        Text("What did you work on?")
                            .font(isWide ? .title3 : .body)
                            .foregroundStyle(.tertiary)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $bodyText)
                        .font(isWide ? .title3 : .body)
                        .focused($focusedField, equals: .body)
                        .scrollContentBackground(.hidden)
                        // Grows to fill the screen, leaving room for recordings.
                        .frame(minHeight: (size.height - (isWide ? 260 : 220) - recordingsHeight).clamped(to: 160...900))
                }

                if !recordings.isEmpty {
                    recordingsSection
                }
            }
            .padding(isWide ? 32 : 20)
            .padding(.bottom, 72) // clear of the Record button
            .frame(maxWidth: isWide ? 820 : 680)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Spacer()
                recordButton
            }
            .padding(isWide ? 32 : 20)
        }
        .navigationTitle(isNew ? "New Practice Note" : "Practice Note")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Delete Practice Note", systemImage: "trash", role: .destructive) {
                    showingDeleteConfirmation = true
                }
            }
        }
        .alert("Delete this Practice Note?", isPresented: $showingDeleteConfirmation) {
            Button("Delete", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteWarning)
        }
        .alert("Rename Recording", isPresented: renameAlertBinding) {
            TextField("Title", text: $renameText)
            Button("Save") { applyRename() }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $trimmingRecording) { recording in
            TrimSheet(title: recording.title, durationSeconds: recording.durationSeconds) { start, end in
                if let index = recordings.firstIndex(where: { $0.id == recording.id }) {
                    recordings[index].durationSeconds = end - start
                }
            }
        }
        .onAppear {
            isNew = !(journal?.practiceNotes.contains { $0.id == practiceNote.id } ?? false)
            if isNew { focusedField = .title }
        }
        .onDisappear(perform: save)
    }

    // MARK: Saving

    private var edited: PracticeNote {
        var edited = practiceNote
        edited.title = title
        edited.body = bodyText
        return edited
    }

    private func save() {
        guard !isDeleted, let journal else { return }
        let edited = edited
        Task {
            do {
                try await journal.save(edited)
            } catch {
                print("PracticeNoteEditor: couldn't save Practice Note \(edited.id): \(error)")
            }
        }
    }

    private func delete() {
        isDeleted = true
        if let journal, !isNew {
            let practiceNote = practiceNote
            Task {
                do {
                    try await journal.delete(practiceNote)
                } catch {
                    print("PracticeNoteEditor: couldn't delete Practice Note \(practiceNote.id): \(error)")
                }
            }
        }
        router.pop()
    }

    // MARK: Recordings

    private var recordingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recordings")
                .font(isWide ? .title2.weight(.semibold) : .headline)
                .padding(.top, 8)

            VStack(spacing: 0) {
                ForEach(recordings) { recording in
                    recordingRow(recording)
                    if recording.id != recordings.last?.id {
                        Divider().padding(.leading, 56)
                    }
                }
            }
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func recordingRow(_ recording: SampleRecording) -> some View {
        let isPlaying = playingRecordingID == recording.id

        return HStack(spacing: 12) {
            Button {
                playingRecordingID = isPlaying ? nil : recording.id
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: isWide ? 40 : 32))
                    .foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause \(recording.title)" : "Play \(recording.title)")

            VStack(alignment: .leading, spacing: 2) {
                Text(recording.title)
                    .font(isWide ? .title3 : .body)
                    .lineLimit(1)
                Text(formatDuration(recording.durationSeconds))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Menu {
                recordingActions(recording)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("More actions for \(recording.title)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .contextMenu { recordingActions(recording) }
    }

    @ViewBuilder
    private func recordingActions(_ recording: SampleRecording) -> some View {
        Button("Rename", systemImage: "pencil") {
            renameText = recording.title
            renamingRecording = recording
        }
        Button("Trim", systemImage: "timeline.selection") {
            trimmingRecording = recording
        }
        Button("Delete", systemImage: "trash", role: .destructive) {
            withAnimation {
                recordings.removeAll { $0.id == recording.id }
                if playingRecordingID == recording.id { playingRecordingID = nil }
            }
        }
    }

    private var recordButton: some View {
        Button {
            focusedField = nil
            router.push(.recorder)
        } label: {
            Label("Record", systemImage: "mic.fill")
                .font(isWide ? .title3.weight(.semibold) : .headline)
                .padding(.horizontal, isWide ? 28 : 20)
                .frame(height: isWide ? 64 : 52)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .tint(.red)
        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
    }

    // MARK: Helpers

    /// Rough height of the recordings section, so the body editor can fill
    /// the rest of the screen.
    private var recordingsHeight: CGFloat {
        recordings.isEmpty ? 0 : 40 + CGFloat(recordings.count) * (isWide ? 64 : 58)
    }

    private var deleteWarning: String {
        switch recordings.count {
        case 0: "This can't be undone."
        case 1: "Its recording will be deleted too. This can't be undone."
        default: "Its \(recordings.count) recordings will be deleted too. This can't be undone."
        }
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(
            get: { renamingRecording != nil },
            set: { if !$0 { renamingRecording = nil } }
        )
    }

    private func applyRename() {
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let target = renamingRecording, !trimmed.isEmpty,
              let index = recordings.firstIndex(where: { $0.id == target.id }) else { return }
        recordings[index].title = trimmed
    }
}

func formatDuration(_ seconds: Double) -> String {
    let total = max(Int(seconds.rounded()), 0)
    return String(format: "%d:%02d", total / 60, total % 60)
}

/// A Recording as the editor shows it; replaced by the real Recording model in
/// ticket 11.
struct SampleRecording: Identifiable, Hashable {
    let id: String
    var title: String
    var durationSeconds: Double
}

#Preview {
    NavigationStack {
        PracticeNoteEditor(practiceNote: PracticeNote(
            id: "preview", userID: "preview", title: "Bach Suite No. 1 Prelude",
            body: "Worked bars 1–22 slowly with the drone on G.",
            createdAt: .now, updatedAt: .now))
    }
    .environmentObject(Router())
}
