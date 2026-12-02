import SwiftUI

struct Tuner: View {
    enum Mode: String, CaseIterable, Identifiable {
        case detect = "Detect"
        case drone = "Play Drone"

        var id: Self { self }
    }

    @State private var mode: Mode = .detect
    @Environment(\.isWideLayout) private var isWideLayout

    var body: some View {
        VStack(spacing: 0) {
            Picker("Tuning Mode", selection: $mode) {
                ForEach(Mode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(isWideLayout ? .large : .regular)
            .frame(maxWidth: isWideLayout ? 520 : 440)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)

            switch mode {
            // `blockedBy` will come from the audio coordinator (drone/metronome
            // playing); empty until it exists.
            case .detect: DetectView(blockedBy: [], onGoToDrone: { mode = .drone })
            case .drone:  DroneView()
            }
        }
        .navigationTitle("Tuner")
    }
}