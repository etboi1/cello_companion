import SwiftUI

// Saves through the Practice Journal whenever the editor goes off screen (tap
// back, or opening the recorder); the journal discards a new Practice Note
// that's still blank. Recordings come from the journal.

struct PracticeNoteEditor: View {
    /// The Practice Note as it was when opened (new ones are unsaved).
    let practiceNote: PracticeNote

    @EnvironmentObject private var router: Router
    @Environment(PracticeJournal.self) private var journal: PracticeJournal?

    @State private var title: String
    @State private var bodyText: String
    /// Not in the journal's list yet when opened.
    @State private var isNew = false
    /// Set once deleted, so leaving the editor doesn't save it again.
    @State private var isDeleted = false

    @State private var showingDeleteConfirmation = false
    /// The Recording loaded into `recordingPlayer`, while it plays.
    @State private var playingRecordingID: Recording.ID?
    @State private var recordingPlayer = AudioFilePlayer()
    @State private var playbackError: String?
    @State private var renamingRecording: Recording?
    @State private var renameText = ""
    /// The Recording being trimmed and its downloaded audio.
    @State private var trimming: TrimTarget?
    @State private var trimmingRecordingID: Recording.ID?
    @State private var trimError: String?

    private struct TrimTarget: Identifiable {
        let recording: Recording
        let audio: RecordedTake
        var id: Recording.ID { recording.id }
    }
    @FocusState private var focusedField: Field?
    @Environment(\.isWideLayout) private var isWide

    private enum Field { case title, body }

    init(practiceNote: PracticeNote) {
        self.practiceNote = practiceNote
        _title = State(initialValue: practiceNote.title)
        _bodyText = State(initialValue: practiceNote.body)
    }

    private var recordings: [Recording] {
        journal?.recordings(for: practiceNote) ?? []
    }

    var body: some View {
        FillingScrollView(alignment: .top) { size in
            VStack(alignment: .leading, spacing: isWide ? 20 : 16) {
                Text(practiceNote.createdAt.formatted(date: .complete, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)

                TextField("Title (optional)", text: $title, axis: .vertical)
                    .font(Theme.heading(isWide ? .largeTitle : .title2))
                    .focused($focusedField, equals: .title)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .body }

                ZStack(alignment: .topLeading) {
                    if bodyText.isEmpty {
                        Text("What did you work on?")
                            .font(isWide ? .title3 : .body)
                            .foregroundStyle(Theme.secondaryText.opacity(0.7))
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
        .themedScreen(title: isNew ? "New Practice Note" : "Practice Note")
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
        .errorAlert("Couldn't play recording", message: $playbackError)
        .errorAlert("Couldn't trim recording", message: $trimError)
        .sheet(item: $trimming) { target in
            TrimSheet(title: target.recording.title, audio: target.audio) { range in
                trim(target.recording, to: range)
            }
        }
        .onChange(of: recordingPlayer.isPlaying) { _, isPlaying in
            if !isPlaying { playingRecordingID = nil }
        }
        .onAppear {
            closeIfDeletedElsewhere()
            isNew = !(journal?.isSaved(practiceNote) ?? false)
            if isNew { focusedField = .title }
        }
        .onChange(of: journal?.wasDeleted(practiceNote)) { closeIfDeletedElsewhere() }
        .onDisappear {
            recordingPlayer.pause()
            save()
        }
    }

    // MARK: Saving

    private var edited: PracticeNote {
        var edited = practiceNote
        edited.title = title
        edited.body = bodyText
        return edited
    }

    private func save() {
        guard !isDeleted else { return }
        journal?.saveInBackground(edited)
    }

    /// Closes the editor when its Practice Note was deleted on another device.
    /// Not while the recorder is open on top: a Take in progress isn't thrown
    /// away, and saving it keeps the Practice Note.
    private func closeIfDeletedElsewhere() {
        guard !isDeleted, journal?.wasDeleted(practiceNote) == true,
              router.path.last == .practiceNote(practiceNote) else { return }
        isDeleted = true
        router.pop()
    }

    private func delete() {
        isDeleted = true
        if !isNew {
            journal?.deleteInBackground(practiceNote)
        }
        router.pop()
    }

    // MARK: Recordings

    private var recordingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recordings")
                .font(Theme.heading(isWide ? .title2 : .headline))
                .padding(.top, 8)

            VStack(spacing: 0) {
                ForEach(recordings) { recording in
                    recordingRow(recording)
                    if recording.id != recordings.last?.id {
                        Divider().padding(.leading, 56)
                    }
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func recordingRow(_ recording: Recording) -> some View {
        let isPlaying = playingRecordingID == recording.id

        return HStack(spacing: 12) {
            Button {
                togglePlayback(of: recording)
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: isWide ? 40 : 32))
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause \(recording.title)" : "Play \(recording.title)")

            VStack(alignment: .leading, spacing: 2) {
                Text(recording.title)
                    .font(isWide ? .title3 : .body)
                    .lineLimit(1)
                Text(trimmingRecordingID == recording.id ? "Trimming…" : formatDuration(recording.durationSeconds))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.secondaryText)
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
    private func recordingActions(_ recording: Recording) -> some View {
        Button("Rename", systemImage: "pencil") {
            renameText = recording.title
            renamingRecording = recording
        }
        // Like Save, Trim is unavailable offline (the trimmed audio replaces
        // the stored file).
        let isOnline = journal?.isOnline ?? false
        Button(isOnline ? "Trim" : "Trim (needs a connection)", systemImage: "timeline.selection") {
            startTrimming(recording)
        }
        .disabled(trimmingRecordingID != nil || !isOnline)
        Button("Delete", systemImage: "trash", role: .destructive) {
            if playingRecordingID == recording.id { recordingPlayer.pause() }
            journal?.deleteInBackground(recording)
        }
    }

    /// Opens the Trim sheet once the Recording's audio is downloaded, using
    /// the file's real length.
    private func startTrimming(_ recording: Recording) {
        guard let journal else { return }
        recordingPlayer.pause()
        Task {
            do {
                let file = try await journal.audioFile(for: recording)
                let audio = RecordedTake(file: file, duration: try await AudioTrimmer.duration(of: file))
                trimming = TrimTarget(recording: recording, audio: audio)
            } catch {
                trimError = "\(recording.title) couldn't be loaded: \(error.localizedDescription)"
            }
        }
    }

    private func trim(_ recording: Recording, to range: ClosedRange<TimeInterval>) {
        guard let journal else { return }
        trimmingRecordingID = recording.id
        Task {
            defer { trimmingRecordingID = nil }
            do {
                _ = try await journal.trim(recording, to: range)
            } catch {
                trimError = error.localizedDescription
            }
        }
    }

    /// Plays a Recording (downloading its audio the first time), or pauses
    /// it if it's playing.
    private func togglePlayback(of recording: Recording) {
        if playingRecordingID == recording.id {
            recordingPlayer.pause()
            return
        }
        guard let journal else { return }
        recordingPlayer.pause()
        Task {
            do {
                let file = try await journal.audioFile(for: recording)
                recordingPlayer.load(file)
                recordingPlayer.play()
                playingRecordingID = recording.id
            } catch {
                playbackError = "\(recording.title) couldn't be loaded: \(error.localizedDescription)"
            }
        }
    }

    private var recordButton: some View {
        Button {
            focusedField = nil
            router.push(.recorder(edited))
        } label: {
            Label("Record", systemImage: "mic.fill")
                .font(isWide ? .title3.weight(.semibold) : .headline)
                .padding(.horizontal, isWide ? 28 : 20)
                .frame(height: isWide ? 64 : 52)
        }
        .buttonStyle(.borderedProminent)
        .foregroundStyle(Theme.background)
        .buttonBorderShape(.capsule)
        .tint(Theme.sharp)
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
        guard let target = renamingRecording, !trimmed.isEmpty, trimmed != target.title else { return }
        journal?.renameInBackground(target, to: trimmed)
    }
}

func formatDuration(_ seconds: Double) -> String {
    let total = max(Int(seconds.rounded()), 0)
    return String(format: "%d:%02d", total / 60, total % 60)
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
