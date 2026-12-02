import SwiftUI

// UI only. Sound, and keeping the drone playing across tabs (with a "now
// playing" indicator), belong to the audio coordinator (not built yet).

struct DroneView: View {
    /// Remembered between launches (device-local setting, per the docs).
    @AppStorage("droneTimbre") private var timbre: DroneTimbre = .cello
    @State private var pitchClass: PitchClass = .c
    @State private var octave = 2
    @State private var isPlaying = false
    @Environment(\.isWideLayout) private var isWide

    private var spacing: CGFloat { isWide ? 16 : 10 }
    private var contentPadding: CGFloat { isWide ? 32 : 20 }
    private var maxContentWidth: CGFloat { isWide ? 760 : 560 }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing), count: 3)
    }

    /// Splits the visible height between the 4 rows of pitch buttons, so the
    /// grid fills the screen on every device (and scrolls if it can't fit).
    private func pitchRowHeight(forVisibleHeight height: CGFloat) -> CGFloat {
        let pickerHeight: CGFloat = isWide ? 40 : 32
        let captionHeight: CGFloat = 16
        let chrome = contentPadding * 2 + pickerHeight + captionHeight + 20 * 2 + spacing * 3
        return ((height - chrome) / 4).clamped(to: 48...(isWide ? 150 : 90))
    }

    private var allowedOctaves: ClosedRange<Int> {
        timbre.range.octaves(for: pitchClass)
    }

    var body: some View {
        // The octave stepper and play button are a regular footer in the
        // layout, so they always sit above the app's bottom bar.
        VStack(spacing: 0) {
            FillingScrollView(alignment: .top) { size in
                let rowHeight = pitchRowHeight(forVisibleHeight: size.height)

                VStack(spacing: 20) {
                    Picker("Drone timbre", selection: timbreSelection) {
                        ForEach(DroneTimbre.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .controlSize(isWide ? .large : .regular)

                    LazyVGrid(columns: columns, spacing: spacing) {
                        ForEach(PitchClass.droneGridOrder) { option in
                            pitchButton(for: option, height: rowHeight)
                        }
                    }

                    Text("\(timbre.label) drone range: \(timbre.range.description)")
                        .font(isWide ? .callout : .caption)
                        .foregroundStyle(.secondary)
                }
                .padding(contentPadding)
                .frame(maxWidth: maxContentWidth)
            }

            Divider()

            HStack(alignment: .bottom) {
                octaveSelector
                Spacer()
                playButton
            }
            .padding(.horizontal, contentPadding)
            .padding(.vertical, isWide ? 20 : 16)
            .frame(maxWidth: maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear(perform: clampOctave)
    }

    private var playButton: some View {
        Button {
            isPlaying.toggle()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .font(isWide ? .title : .title3)
                Text(isPlaying ? "Stop" : "Play \(Pitch(pitchClass, octave: octave).name)")
                    .font((isWide ? Font.headline : .caption.weight(.semibold)).monospacedDigit())
            }
            .frame(width: isWide ? 150 : 96, height: isWide ? 88 : 64)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .accessibilityLabel(isPlaying ? "Stop drone" : "Play drone \(Pitch(pitchClass, octave: octave).spokenName)")
    }

    private var octaveSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Octave")
                .font(isWide ? .subheadline : .caption)
                .foregroundStyle(.secondary)

            HStack(spacing: isWide ? 24 : 18) {
                octaveButton(symbol: "minus", change: -1)
                    .disabled(octave <= allowedOctaves.lowerBound)
                    .accessibilityLabel("Decrease octave")

                Text("\(octave)")
                    .font((isWide ? Font.largeTitle : .title2).weight(.semibold).monospacedDigit())
                    .frame(minWidth: isWide ? 44 : 32)
                    .accessibilityLabel("Octave \(octave)")

                octaveButton(symbol: "plus", change: 1)
                    .disabled(octave >= allowedOctaves.upperBound)
                    .accessibilityLabel("Increase octave")
            }
        }
    }

    private var timbreSelection: Binding<DroneTimbre> {
        Binding(
            get: { timbre },
            set: { newTimbre in
                timbre = newTimbre
                clampOctave()
            }
        )
    }

    private func clampOctave() {
        octave = min(max(octave, allowedOctaves.lowerBound), allowedOctaves.upperBound)
    }

    private func pitchButton(for option: PitchClass, height: CGFloat) -> some View {
        let isSelected = pitchClass == option
        let isInRange = timbre.range.octaves(for: option).contains(octave)

        return Button {
            pitchClass = option
            clampOctave()
        } label: {
            Text(option.name)
                .font(.system(size: (height * 0.36).clamped(to: 20...46), weight: isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(
                    isSelected ? Color.accentColor : Color.secondary.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: isWide ? 18 : 12)
                )
        }
        .buttonStyle(.plain)
        .disabled(!isInRange)
        .opacity(isInRange ? 1 : 0.4)
        .accessibilityLabel("\(option.spokenName) pitch")
        .accessibilityValue(isSelected ? "Selected" : "")
    }

    private func octaveButton(symbol: String, change: Int) -> some View {
        Button {
            octave += change
        } label: {
            Image(systemName: symbol)
                .font(isWide ? .title2 : .headline)
                .frame(width: isWide ? 60 : 44, height: isWide ? 60 : 44)
                .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: isWide ? 14 : 10))
        }
        .buttonStyle(.plain)
    }
}

extension PitchClass {
    /// The Drone grid lists pitch classes starting from A.
    static let droneGridOrder: [PitchClass] = [
        .a, .aSharp, .b, .c, .cSharp, .d, .dSharp, .e, .f, .fSharp, .g, .gSharp
    ]
}

#Preview {
    NavigationStack { DroneView() }
}
