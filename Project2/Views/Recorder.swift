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

    @State private var elapsed: TimeInterval = 0
    @State private var levels: [CGFloat] = Array(repeating: 0.04, count: Self.levelCount)
    @State private var takePlayer = AudioFilePlayer()

    @State private var showingDiscardConfirmation = false
    @Environment(\.isWideLayout) private var isWide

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

            FillingScrollView { size in
                // The level meter takes the height the time readout leaves.
                let meterHeight = (size.height - (isWide ? 260 : 170)).clamped(to: 60...(isWide ? 280 : 160))

                VStack(spacing: 0) {
                    Text(formatTime(phase == .stopped ? (takePlayer.position > 0 ? takePlayer.position : recordedDuration) : elapsed))
                        .font(.system(size: isWide ? 96 : 56, weight: .light, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                        .accessibilityLabel("Time")

                    Text(statusText)
                        .font(isWide ? .title3 : .subheadline)
                        .foregroundStyle(phase == .recording ? Color.red : Color.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)

                    LevelMeter(levels: levels, isActive: phase == .recording)
                        .frame(height: meterHeight)
                        .padding(.top, isWide ? 48 : 32)
                        .accessibilityLabel("Microphone input level")
                }
                .padding(.horizontal, isWide ? 32 : 20)
                .padding(.vertical, 16)
            }

            Group {
                if phase == .stopped {
                    reviewControls
                } else {
                    recordingControls
                }
            }
            .padding(.horizontal, isWide ? 32 : 20)
            .padding(.top, 8)
            .padding(.bottom, isWide ? 40 : 24)
        }
        .frame(maxWidth: isWide ? 760 : 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .navigationBarBackButtonHidden(true)
        .navigationTitle("")
        .task(id: phase) { await followRecording() }
        .errorAlert("Couldn't save recording", message: $saveError)
        .sheet(isPresented: $showingTrim) {
            if let take = audio.recording.take {
                TrimSheet(title: "Recording", file: take.file, durationSeconds: take.duration, onSave: trim)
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

    // MARK: Header

    private var header: some View {
        HStack {
            if phase == .ready {
                Button("Cancel") { router.pop() }
            }
            Spacer()
            Text("Recording")
                .font(isWide ? .title3.weight(.semibold) : .headline)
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
        let recordSize: CGFloat = isWide ? 112 : 84
        let sideSize: CGFloat = isWide ? 84 : 64
        return HStack(spacing: isWide ? 64 : 48) {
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
                        .strokeBorder(Color.secondary.opacity(0.4), lineWidth: 4)
                        .frame(width: recordSize, height: recordSize)
                    if phase == .ready {
                        Circle().fill(Color.red).frame(width: recordSize * 0.79, height: recordSize * 0.79)
                    } else {
                        RoundedRectangle(cornerRadius: recordSize * 0.1).fill(Color.red).frame(width: recordSize * 0.4, height: recordSize * 0.4)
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
                        .foregroundStyle(Color.accentColor)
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
                .tint(.red)
                .disabled(isSaving || isTrimming)

                Button {
                    takePlayer.pause()
                    showingTrim = true
                } label: {
                    if isTrimming {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .frame(height: isWide ? 48 : 36)
                    } else {
                        actionLabel("Trim", systemImage: "timeline.selection")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isSaving || isTrimming)

                Button(action: save) {
                    if isSaving {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .frame(height: isWide ? 48 : 36)
                    } else {
                        actionLabel("Save", systemImage: "checkmark")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSaving || isTrimming || !canSave)
            }

            if !canSave {
                Label("Saving needs an internet connection.", systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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
                let file = try await AudioTrimmer.trim(take.file, to: range)
                let duration = try await AudioTrimmer.duration(of: file)
                audio.replaceTake(with: RecordedTake(file: file, duration: duration))
                takePlayer.load(file)
                elapsed = duration
            } catch {
                saveError = "The recording couldn't be trimmed: \(error.localizedDescription)"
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

    private func actionLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(isWide ? .title3.weight(.semibold) : .headline)
            .frame(maxWidth: .infinity)
            .frame(height: isWide ? 48 : 36)
    }

    private func circleButton(systemImage: String, label: String, size: CGFloat, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(isWide ? .title : .title2)
                .foregroundStyle(Color.primary)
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
                        .fill(isActive ? Color.red : Color.secondary.opacity(0.4))
                        .frame(width: barWidth, height: max(geometry.size.height * levels[index], 4))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .animation(.linear(duration: 0.08), value: levels)
        }
    }
}

// MARK: - Trim sheet (shared with the Practice Note editor)

/// Lets the user Trim audio off the start and/or end of a Take or Recording,
/// previewing the part that's kept.
struct TrimSheet: View {
    let title: String
    /// The audio to trim (a local file).
    let file: URL
    let durationSeconds: TimeInterval
    let onSave: (_ range: ClosedRange<TimeInterval>) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var start: TimeInterval = 0
    @State private var end: TimeInterval = 0
    @State private var preview = AudioFilePlayer()

    private let minimumLength: TimeInterval = 0.5

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                TrimTimeline(duration: durationSeconds, start: start, end: end)
                    .frame(height: 64)

                HStack {
                    timeColumn("Start", start)
                    Spacer()
                    timeColumn("Length", end - start)
                    Spacer()
                    timeColumn("End", end)
                }

                Button {
                    preview.isPlaying ? preview.pause() : preview.play(start...end)
                } label: {
                    Label(preview.isPlaying ? "Stop Preview" : "Preview", systemImage: preview.isPlaying ? "stop.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Trim start").font(.subheadline.weight(.medium))
                    Slider(value: $start, in: 0...max(durationSeconds, minimumLength))
                        .onChange(of: start) { _, newValue in
                            if newValue > end - minimumLength { start = max(end - minimumLength, 0) }
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Trim end").font(.subheadline.weight(.medium))
                    Slider(value: $end, in: 0...max(durationSeconds, minimumLength))
                        .onChange(of: end) { _, newValue in
                            if newValue < start + minimumLength { end = min(start + minimumLength, durationSeconds) }
                        }
                }

                Spacer()
            }
            .padding(20)
            .navigationTitle("Trim \(title)")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        preview.pause()
                        onSave(start...end)
                        dismiss()
                    }
                    .disabled(start == 0 && end == durationSeconds)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            start = 0
            end = durationSeconds
            preview.load(file)
        }
        .onDisappear { preview.pause() }
    }

    private func timeColumn(_ label: String, _ value: TimeInterval) -> some View {
        VStack(spacing: 2) {
            Text(formatDuration(value))
                .font(.headline.monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct TrimTimeline: View {
    let duration: TimeInterval
    let start: TimeInterval
    let end: TimeInterval

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let safeDuration = max(duration, 0.001)
            let startX = width * start / safeDuration
            let endX = width * end / safeDuration

            ZStack(alignment: .leading) {
                // Placeholder waveform
                HStack(spacing: 2) {
                    ForEach(0..<60, id: \.self) { index in
                        Capsule()
                            .fill(Color.secondary.opacity(0.35))
                            .frame(height: geometry.size.height * (0.25 + 0.6 * abs(sin(Double(index) * 0.7))))
                    }
                }
                .frame(maxHeight: .infinity)

                Rectangle()
                    .fill(Color.accentColor.opacity(0.18))
                    .overlay(
                        Rectangle().strokeBorder(Color.accentColor, lineWidth: 2)
                    )
                    .frame(width: max(endX - startX, 2))
                    .offset(x: startX)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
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
