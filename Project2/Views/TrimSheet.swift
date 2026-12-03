import SwiftUI

// Shared by the recorder (trimming a Take) and the Practice Note editor
// (trimming a saved Recording).

/// Lets the user Trim audio off the start and/or end of a Take or Recording,
/// previewing the part that's kept.
struct TrimSheet: View {
    let title: String
    /// The audio to trim: a local file and its real length.
    let audio: RecordedTake
    let onSave: (_ range: ClosedRange<TimeInterval>) -> Void

    private var durationSeconds: TimeInterval { audio.duration }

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
            .themedScreen(title: "Trim \(title)", showsAppControls: false)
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
            preview.load(audio.file)
        }
        .onDisappear { preview.pause() }
    }

    private func timeColumn(_ label: String, _ value: TimeInterval) -> some View {
        VStack(spacing: 2) {
            Text(formatDuration(value))
                .font(.headline.monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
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
                            .fill(Theme.secondaryText.opacity(0.35))
                            .frame(height: geometry.size.height * (0.25 + 0.6 * abs(sin(Double(index) * 0.7))))
                    }
                }
                .frame(maxHeight: .infinity)

                Rectangle()
                    .fill(Theme.accent.opacity(0.18))
                    .overlay(
                        Rectangle().strokeBorder(Theme.accent, lineWidth: 2)
                    )
                    .frame(width: max(endX - startX, 2))
                    .offset(x: startX)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }
}
