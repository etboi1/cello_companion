import SwiftUI

// Records through the audio coordinator (one microphone user at a time; the
// Metronome may keep playing). Trim replaces the Take with the trimmed audio;
// Save uploads the Take as a Recording on the Practice Note.

/// Full-screen recorder pushed from a Practice Note. The bottom bar is hidden
/// (the router path is non-empty) and there's no back button, so the user can't
/// leave mid-recording.
struct Recorder: View {
    private enum Phase { case ready, recording, paused, stopped }

    /// Where a saved Take goes.
    let practiceNote: PracticeNote

    @EnvironmentObject private var router: Router
    @Environment(AudioCoordinator.self) private var audio
    @Environment(PracticeJournal.self) private var journal: PracticeJournal?
    @State private var isSaving = false
    @State private var isTrimming = false
    @State private var showingTrim = false
    @State private var saveError: String?
    @State private var trimError: String?

    /// Saving or trimming: the review buttons wait.
    private var isBusy: Bool { isSaving || isTrimming }

    @State private var elapsed: TimeInterval = 0
    @State private var levels: [CGFloat] = Array(repeating: 0.04, count: Self.levelCount)
    @State private var takePlayer = AudioFilePlayer()

    @State private var showingDiscardConfirmation = false
    @Environment(\.isWideLayout) private var isWide
    @Environment(\.isShortLayout) private var isShort

    private static let levelCount = 48
    private static let tick: Duration = .milliseconds(80)

    private var phase: Phase {
        switch audio.recording {
        case .none: .ready
        case .recording: .recording
        case .paused: .paused
        case .stopped: .stopped
        }
    }

    private var recordedDuration: TimeInterval {
        audio.recording.take?.duration ?? elapsed
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 8)

            if isShort {
                // Landscape on a phone: time and meter on the left, controls
                // on the right.
                HStack(spacing: 24) {
                    VStack(spacing: 0) {
                        timeAndStatus
                        LevelMeter(levels: levels, isActive: phase == .recording)
                            .padding(.top, 12)
                            .accessibilityLabel("Microphone input level")
                    }
                    controls
                        .frame(width: 320)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
            } else {
                FillingScrollView { size in
                    // The level meter takes the height the time readout leaves.
                    let meterHeight = (size.height - (isWide ? 260 : 170)).clamped(to: 60...(isWide ? 280 : 160))

                    VStack(spacing: 0) {
                        timeAndStatus
                        LevelMeter(levels: levels, isActive: phase == .recording)
                            .frame(height: meterHeight)
                            .padding(.top, isWide ? 48 : 32)
                            .accessibilityLabel("Microphone input level")
                    }
                    .padding(.horizontal, isWide ? 32 : 20)
                    .padding(.vertical, 16)
                }

                controls
                    .padding(.horizontal, isWide ? 32 : 20)
                    .padding(.top, 8)
                    .padding(.bottom, isWide ? 40 : 24)
            }
        }
        .frame(maxWidth: isShort ? .infinity : (isWide ? 760 : 560))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationBarBackButtonHidden(true)
        .navigationTitle("")
        .task(id: phase) { await followRecording() }
        .errorAlert("Couldn't save recording", message: $saveError)
        .errorAlert("Couldn't trim recording", message: $trimError)
        .sheet(isPresented: $showingTrim) {
            if let take = audio.recording.take {
                TrimSheet(title: "Recording", audio: take, onSave: trim)
            }
        }
        .alert("Discard this recording?", isPresented: $showingDiscardConfirmation) {
            Button("Discard", role: .destructive) {
                takePlayer.pause()
                audio.discardRecording()
                router.pop()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The audio you just recorded will be lost.")
        }
    }

    private var timeAndStatus: some View {
        VStack(spacing: 4) {
            Text(formatTime(phase == .stopped ? (takePlayer.position > 0 ? takePlayer.position : recordedDuration) : elapsed))
                .font(Theme.display(size: isWide ? 96 : (isShort ? 48 : 60), weight: .regular).monospacedDigit())
                .contentTransition(.numericText())
                .accessibilityLabel("Time")

            Text(statusText)
                .font(isWide ? .title3 : .subheadline)
                .foregroundStyle(phase == .recording ? Theme.sharp : Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var controls: some View {
        if phase == .stopped {
            reviewControls
        } else {
            recordingControls
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            if phase == .ready {
                Button("Cancel") { router.pop() }
            }
            Spacer()
            Text("Recording")
                .font(Theme.heading(isWide ? .title3 : .headline))
            Spacer()
            if phase == .ready {
                // Balances the Cancel button so the title stays centred.
                Button("Cancel") {}.hidden()
            }
        }
        .frame(height: 44)
    }

    private var statusText: String {
        switch (phase, audio.recordingProblem) {
        case (.ready, .microphoneDenied?): "Allow microphone access in Settings to record"
        case (.ready, .unavailable?): "The microphone isn't available right now"
        case (.ready, nil): "Tap record to start"
        case (.recording, _): "Recording"
        case (.paused, _): "Paused"
        case (.stopped, _): "Ready to review"
        }
    }

    // MARK: Recording controls

    private var recordingControls: some View {
        let recordSize: CGFloat = isWide ? 112 : (isShort ? 68 : 84)
        let sideSize: CGFloat = isWide ? 84 : (isShort ? 52 : 64)
        return HStack(spacing: isWide ? 64 : (isShort ? 28 : 48)) {
            // Pause / resume
            circleButton(
                systemImage: phase == .paused ? "play.fill" : "pause.fill",
                label: phase == .paused ? "Resume" : "Pause",
                size: sideSize,
                tint: .secondary
            ) {
                phase == .paused ? audio.resumeRecording() : audio.pauseRecording()
            }
            .disabled(phase == .ready)
            .opacity(phase == .ready ? 0.3 : 1)

            // Record / stop
            Button {
                switch phase {
                case .ready: Task { await audio.startRecording() }
                case .recording, .paused: audio.stopRecording()
                case .stopped: break
                }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(Theme.divider, lineWidth: 4)
                        .frame(width: recordSize, height: recordSize)
                    if phase == .ready {
                        Circle().fill(Theme.sharp).frame(width: recordSize * 0.79, height: recordSize * 0.79)
                    } else {
                        RoundedRectangle(cornerRadius: recordSize * 0.1).fill(Theme.sharp).frame(width: recordSize * 0.4, height: recordSize * 0.4)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(phase == .ready ? "Start recording" : "Stop recording")

            // Spacer to keep the record button centred.
            Color.clear.frame(width: sideSize, height: sideSize)
        }
        .animation(.spring(duration: 0.25), value: phase)
    }

    // MARK: Review controls (after stopping)

    private var reviewControls: some View {
        @Bindable var takePlayer = takePlayer
        return VStack(spacing: 20) {
            HStack(spacing: 12) {
                Button {
                    takePlayer.togglePlayback()
                } label: {
                    Image(systemName: takePlayer.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: isWide ? 56 : 44))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(takePlayer.isPlaying ? "Pause playback" : "Play recording")

                Slider(value: $takePlayer.position, in: 0...max(takePlayer.duration, 0.1))
                    .accessibilityLabel("Playback position")
            }

            HStack(spacing: 12) {
                Button(role: .destructive) {
                    takePlayer.pause()
                    showingDiscardConfirmation = true
                } label: {
                    actionLabel("Discard", systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .tint(Theme.sharp)
                .disabled(isBusy)

                Button {
                    takePlayer.pause()
                    showingTrim = true
                } label: {
                    actionLabel("Trim", systemImage: "timeline.selection", inProgress: isTrimming)
                }
                .buttonStyle(.bordered)
                .disabled(isBusy)

                Button(action: save) {
                    actionLabel("Save", systemImage: "checkmark", inProgress: isSaving)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.background)
                .disabled(isBusy || !canSave)
            }

            if !canSave {
                Label(PracticeJournal.OfflineError.cannotSaveRecording.localizedDescription, systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    private var canSave: Bool { journal?.isOnline ?? false }

    /// Replaces the Take with just `range` of it.
    private func trim(_ range: ClosedRange<TimeInterval>) {
        guard let take = audio.recording.take else { return }
        isTrimming = true
        Task {
            defer { isTrimming = false }
            do {
                let trimmed = try await AudioTrimmer.trim(take.file, to: range)
                audio.replaceTake(with: trimmed)
                takePlayer.load(trimmed.file)
                elapsed = trimmed.duration
            } catch {
                trimError = error.localizedDescription
            }
        }
    }

    /// Uploads the Take as a Recording, then returns to the Practice Note.
    private func save() {
        guard let journal, let take = audio.recording.take else { return }
        takePlayer.pause()
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                _ = try await journal.saveTake(take, to: practiceNote)
                audio.finishTake()
                router.pop()
            } catch {
                saveError = error.localizedDescription
            }
        }
    }

    /// A review button's label, or a spinner while its action runs.
    @ViewBuilder
    private func actionLabel(_ title: String, systemImage: String, inProgress: Bool = false) -> some View {
        Group {
            if inProgress {
                ProgressView()
            } else {
                Label(title, systemImage: systemImage)
                    .font(isWide ? .title3.weight(.semibold) : .headline)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: isWide ? 48 : 36)
    }

    private func circleButton(systemImage: String, label: String, size: CGFloat, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(isWide ? .title : .title2)
                .foregroundStyle(Theme.primaryText)
                .frame(width: size, height: size)
                .background(tint.opacity(0.15), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Following the recorder

    /// While recording, polls the elapsed time and input level; once stopped,
    /// loads the take for playback.
    private func followRecording() async {
        switch phase {
        case .stopped:
            levels = Array(repeating: 0.04, count: Self.levelCount)
            if let take = audio.recording.take {
                takePlayer.load(take.file)
                elapsed = take.duration
            }
        case .recording:
            while !Task.isCancelled {
                elapsed = audio.recordingTime
                levels = Array(levels.dropFirst()) + [CGFloat(max(audio.recordingLevel, 0.04))]
                try? await Task.sleep(for: Self.tick)
            }
        case .paused:
            elapsed = audio.recordingTime
        case .ready:
            elapsed = 0
        }
    }
}

// MARK: - Level meter

private struct LevelMeter: View {
    let levels: [CGFloat]
    let isActive: Bool

    var body: some View {
        GeometryReader { geometry in
            let count = CGFloat(max(levels.count, 1))
            let spacing: CGFloat = 3
            let barWidth = max((geometry.size.width - spacing * (count - 1)) / count, 1)

            HStack(alignment: .center, spacing: spacing) {
                ForEach(levels.indices, id: \.self) { index in
                    Capsule()
                        .fill(isActive ? Theme.sharp : Theme.divider)
                        .frame(width: barWidth, height: max(geometry.size.height * levels[index], 4))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .animation(.linear(duration: 0.08), value: levels)
        }
    }
}

private func formatTime(_ seconds: TimeInterval) -> String {
    let total = max(seconds, 0)
    let minutes = Int(total) / 60
    let secs = Int(total) % 60
    let tenths = Int((total * 10).truncatingRemainder(dividingBy: 10))
    return String(format: "%d:%02d.%d", minutes, secs, tenths)
}

#Preview {
    NavigationStack {
        Recorder(practiceNote: PracticeNote(id: "preview", userID: "preview", title: "", body: "",
                                            createdAt: .now, updatedAt: .now))
    }
        .environmentObject(Router())
        .environment(AudioCoordinator.forPreview())
}
