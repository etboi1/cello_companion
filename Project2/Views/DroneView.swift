import SwiftUI

// The selection and playback live in the audio coordinator, so the Drone keeps
// playing (and the screen shows it) across tab changes.

struct DroneView: View {
    @Environment(AudioCoordinator.self) private var audio
    @Environment(\.isWideLayout) private var isWide
    @Environment(\.isShortLayout) private var isShort

    private var timbre: DroneTimbre { audio.droneTimbre }
    private var pitchClass: PitchClass { audio.dronePitch.pitchClass }
    private var octave: Int { audio.dronePitch.octave }
    private var isPlaying: Bool { audio.isDronePlaying }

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
        if isShort {
            sideBySide
        } else {
            stacked
        }
    }

    /// Landscape on a phone: the 12 Pitch classes in two rows on the left;
    /// timbre, octave, and Play on the right.
    private var sideBySide: some View {
        GeometryReader { geometry in
            let rowHeight = ((geometry.size.height - spacing) / 2).clamped(to: 40...120)
            HStack(alignment: .center, spacing: 20) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: 6), spacing: spacing) {
                    ForEach(PitchClass.droneGridOrder) { option in
                        pitchButton(for: option, height: rowHeight)
                    }
                }

                VStack(spacing: 10) {
                    timbrePicker
                    problemMessage
                    Text("\(timbre.label) drone range: \(timbre.range.description)")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        octaveSelector
                        Spacer()
                        playButton
                    }
                }
                .frame(width: 280)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
    }

    private var timbrePicker: some View {
        Picker("Drone timbre", selection: timbreSelection) {
            ForEach(DroneTimbre.allCases) { option in
                Text(option.label).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(isWide ? .large : .regular)
    }

    @ViewBuilder
    private var problemMessage: some View {
        if let problem = audio.playbackProblem, problem == .droneUnavailable {
            Text(problem.message)
                .font(isWide ? .callout : .caption)
                .foregroundStyle(Theme.sharp)
        }
    }

    private var stacked: some View {
        // The octave stepper and play button are a regular footer in the
        // layout, so they always sit above the app's bottom bar.
        VStack(spacing: 0) {
            FillingScrollView(alignment: .top) { size in
                let rowHeight = pitchRowHeight(forVisibleHeight: size.height)

                VStack(spacing: 20) {
                    timbrePicker

                    LazyVGrid(columns: columns, spacing: spacing) {
                        ForEach(PitchClass.droneGridOrder) { option in
                            pitchButton(for: option, height: rowHeight)
                        }
                    }

                    problemMessage

                    Text("\(timbre.label) drone range: \(timbre.range.description)")
                        .font(isWide ? .callout : .caption)
                        .foregroundStyle(Theme.secondaryText)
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
    }

    private var playButton: some View {
        Button {
            isPlaying ? audio.stopDrone() : audio.startDrone()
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
        .foregroundStyle(Theme.background)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .accessibilityLabel(isPlaying ? "Stop drone" : "Play drone \(Pitch(pitchClass, octave: octave).spokenName)")
    }

    private var octaveSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Octave")
                .font(isWide ? .subheadline : .caption)
                .foregroundStyle(Theme.secondaryText)

            HStack(spacing: isWide ? 24 : 18) {
                octaveButton(symbol: "minus", change: -1)
                    .disabled(octave <= allowedOctaves.lowerBound)
                    .accessibilityLabel("Decrease octave")

                Text("\(octave)")
                    .font(Theme.display(size: isWide ? 34 : 26).monospacedDigit())
                    .frame(minWidth: isWide ? 44 : 32)
                    .accessibilityLabel("Octave \(octave)")

                octaveButton(symbol: "plus", change: 1)
                    .disabled(octave >= allowedOctaves.upperBound)
                    .accessibilityLabel("Increase octave")
            }
        }
    }

    /// The coordinator keeps the Pitch inside the new timbre's range.
    private var timbreSelection: Binding<DroneTimbre> {
        Binding(get: { audio.droneTimbre }, set: { audio.droneTimbre = $0 })
    }

    private func select(_ pitchClass: PitchClass, octave: Int) {
        audio.dronePitch = timbre.range.clamped(Pitch(pitchClass, octave: octave))
    }

    private func pitchButton(for option: PitchClass, height: CGFloat) -> some View {
        let isSelected = pitchClass == option
        let isInRange = timbre.range.octaves(for: option).contains(octave)

        return Button {
            select(option, octave: octave)
        } label: {
            Text(option.name)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .font(.system(size: (height * 0.36).clamped(to: 20...46), weight: isSelected ? .semibold : .regular, design: .serif))
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .foregroundStyle(isSelected ? Theme.background : Theme.primaryText)
                .background(
                    isSelected ? Theme.accent : Theme.surface,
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
            select(pitchClass, octave: octave + change)
        } label: {
            Image(systemName: symbol)
                .font(isWide ? .title2 : .headline)
                .frame(width: isWide ? 60 : 44, height: isWide ? 60 : 44)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: isWide ? 14 : 10))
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
        .environment(AudioCoordinator.forPreview())
}
