import SwiftUI

/// Shown above the tab bar while the Drone or Metronome plays, so either can
/// be seen and stopped from any tab.
struct NowPlayingBar: View {
    @Environment(AudioCoordinator.self) private var audio

    var body: some View {
        if audio.isDronePlaying || audio.isMetronomePlaying {
            HStack(spacing: 10) {
                if audio.isDronePlaying {
                    item(icon: "waveform", text: "Drone \(audio.dronePitch.name)",
                         stopLabel: "Stop drone", stop: audio.stopDrone)
                }
                if audio.isMetronomePlaying {
                    item(icon: "metronome", text: "\(audio.metronome.bpm) BPM",
                         stopLabel: "Stop metronome", stop: audio.stopMetronome)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(Theme.surface)
            .overlay(alignment: .top) { Theme.divider.frame(height: 1) }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func item(icon: String, text: String, stopLabel: String, stop: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .symbolEffect(.variableColor.iterative, options: .repeating)
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.subheadline.weight(.medium).monospacedDigit())
            Button(action: stop) {
                Image(systemName: "stop.fill")
                    .font(.subheadline)
                    .frame(width: 32, height: 32)
                    .background(Theme.surface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(stopLabel)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 2)
        .background(Theme.background, in: Capsule())
        .accessibilityElement(children: .contain)
    }
}
