import SwiftUI

struct Tuner: View {
    enum Mode: String, CaseIterable, Identifiable {
        case detect = "Detect"
        case drone = "Play Drone"

        var id: Self { self }
    }

    @State private var mode: Mode = Tuner.launchMode

    /// Opens on Detect. (Debug builds accept `-launchTunerMode drone`, used to
    /// screenshot the Play Drone screen.)
    private static var launchMode: Mode {
        #if DEBUG
        UserDefaults.standard.string(forKey: "launchTunerMode") == "drone" ? .drone : .detect
        #else
        .detect
        #endif
    }
    @Environment(\.isWideLayout) private var isWideLayout
    @Environment(\.isShortLayout) private var isShort

    var body: some View {
        VStack(spacing: 0) {
            if !isShort {
                modePicker
                    .frame(maxWidth: isWideLayout ? 520 : 440)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
            }

            switch mode {
            case .detect: DetectView(onGoToDrone: { mode = .drone })
            case .drone:  DroneView()
            }
        }
        .themedScreen(title: "Tuner")
        .toolbar {
            // In landscape the switch replaces the title, saving a row.
            if isShort {
                ToolbarItem(placement: .principal) {
                    modePicker.frame(width: 280)
                }
            }
        }
    }

    private var modePicker: some View {
        Picker("Tuning Mode", selection: $mode) {
            ForEach(Mode.allCases) { mode in
                Text(mode.rawValue).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(isWideLayout ? .large : .regular)
    }
}