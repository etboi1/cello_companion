import SwiftUI

// UI only. Sound, and keeping the metronome running across tabs, belong to the
// audio coordinator (not built yet). The beat blocks animate visually while
// "playing" so the layout and tap interactions can be exercised.

struct Metronome: View {
    @State private var timeSignature: TimeSignature = .fourFour
    @State private var subdivision: Subdivision = .none
    @State private var beatSounds: [BeatSound] = TimeSignature.fourFour.defaultBeatSounds
    @State private var bpm = Self.defaultBPM
    @State private var isPlaying = false
    @State private var currentBeat: Int?
    @State private var tapTimes: [Date] = []
    @Environment(\.isWideLayout) private var isWide

    private static let defaultBPM = 100
    private static let bpmRange = 30...300
    private static let tapResetInterval: TimeInterval = 2

    var body: some View {
        VStack(spacing: 0) {
            FillingScrollView { size in
                // Beat blocks take whatever height the play button and caption
                // leave, within limits.
                let blockArea = (size.height - (isWide ? 260 : 190)).clamped(to: 90...(isWide ? 340 : 200))

                VStack(spacing: isWide ? 40 : 28) {
                    beatBlocks(areaHeight: blockArea)

                    Text("Tap a beat to change its sound")
                        .font(isWide ? .callout : .caption)
                        .foregroundStyle(.secondary)

                    playButton
                }
                .padding(isWide ? 32 : 20)
                .frame(maxWidth: isWide ? 900 : 560)
            }

            Divider()

            controls
                .padding(isWide ? 32 : 20)
                .frame(maxWidth: isWide ? 760 : 560)
                .frame(maxWidth: .infinity)
        }
        .navigationTitle("Metronome")
        .task(id: TickKey(isPlaying: isPlaying, bpm: bpm, beats: beatSounds.count)) {
            await runVisualTicks()
        }
    }

    // MARK: Beat blocks

    private func beatBlocks(areaHeight: CGFloat) -> some View {
        let accentHeight = areaHeight - 24
        return HStack(alignment: .bottom, spacing: isWide ? 16 : 10) {
            ForEach(beatSounds.indices, id: \.self) { index in
                BeatBlock(
                    sound: beatSounds[index],
                    isCurrent: currentBeat == index,
                    number: index + 1,
                    accentHeight: accentHeight,
                    maxWidth: isWide ? 110 : 56
                )
                    .onTapGesture { beatSounds[index] = beatSounds[index].next }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Beat \(index + 1)")
                    .accessibilityValue(beatSounds[index].label)
                    .accessibilityHint("Double tap to change the beat sound")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { beatSounds[index] = beatSounds[index].next }
            }
        }
        .frame(height: areaHeight, alignment: .bottom)
        .animation(.easeOut(duration: 0.12), value: currentBeat)
        .animation(.spring(duration: 0.25), value: beatSounds)
    }

    private var playButton: some View {
        Button {
            isPlaying.toggle()
        } label: {
            Label(isPlaying ? "Stop" : "Start", systemImage: isPlaying ? "stop.fill" : "play.fill")
                .font((isWide ? Font.title : .title3).weight(.semibold))
                .frame(width: isWide ? 240 : 160, height: isWide ? 72 : 52)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
    }

    // MARK: Controls

    private var controls: some View {
        Grid(horizontalSpacing: isWide ? 16 : 12, verticalSpacing: isWide ? 16 : 12) {
            GridRow {
                timeSignatureMenu
                subdivisionMenu
            }
            GridRow {
                tapButton
                tempoStepper
            }
        }
    }

    private var timeSignatureMenu: some View {
        Menu {
            Picker("Time signature", selection: timeSignatureSelection) {
                ForEach(TimeSignature.allCases) { signature in
                    Text(signature.label).tag(signature)
                }
            }
        } label: {
            controlLabel(title: "Time", value: timeSignature.label)
        }
        .accessibilityLabel("Time signature, \(timeSignature.label)")
    }

    private var subdivisionMenu: some View {
        Menu {
            Picker("Subdivision", selection: $subdivision) {
                ForEach(Subdivision.allCases) { option in
                    Text(option.menuLabel).tag(option)
                }
            }
        } label: {
            controlLabel(title: "Subdivision", value: subdivision.shortLabel)
        }
        .accessibilityLabel("Subdivision, \(subdivision.menuLabel)")
    }

    private var tapButton: some View {
        Button(action: registerTap) {
            controlLabel(title: "Tap tempo", value: "Tap")
        }
        .buttonStyle(.plain)
    }

    private var tempoStepper: some View {
        HStack(spacing: 0) {
            tempoButton(symbol: "minus", change: -1)
                .disabled(bpm <= Self.bpmRange.lowerBound)
                .accessibilityLabel("Decrease tempo")

            VStack(spacing: 0) {
                Text("\(bpm)")
                    .font((isWide ? Font.largeTitle : .title2).weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText(value: Double(bpm)))
                Text("BPM")
                    .font(isWide ? .footnote : .caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Tempo \(bpm) beats per minute")

            tempoButton(symbol: "plus", change: 1)
                .disabled(bpm >= Self.bpmRange.upperBound)
                .accessibilityLabel("Increase tempo")
        }
        .frame(height: controlHeight)
        .frame(maxWidth: .infinity)
        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }

    private var controlHeight: CGFloat { isWide ? 92 : 64 }

    private func tempoButton(symbol: String, change: Int) -> some View {
        Button {
            setBPM(bpm + change)
        } label: {
            Image(systemName: symbol)
                .font(isWide ? .title2 : .headline)
                .frame(width: isWide ? 72 : 44, height: controlHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }

    private func controlLabel(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font((isWide ? Font.largeTitle : .title2).weight(.semibold))
            Text(title)
                .font(isWide ? .footnote : .caption2)
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.primary)
        .frame(maxWidth: .infinity)
        .frame(height: controlHeight)
        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Behaviour

    private var timeSignatureSelection: Binding<TimeSignature> {
        Binding(
            get: { timeSignature },
            set: { newValue in
                timeSignature = newValue
                beatSounds = newValue.defaultBeatSounds
                currentBeat = nil
            }
        )
    }

    private func setBPM(_ value: Int) {
        withAnimation { bpm = min(max(value, Self.bpmRange.lowerBound), Self.bpmRange.upperBound) }
    }

    /// Tempo is the average interval of the last 4 taps. A pause of more than
    /// 2 seconds holds the current tempo and starts a fresh average.
    private func registerTap() {
        let now = Date()
        if let last = tapTimes.last, now.timeIntervalSince(last) > Self.tapResetInterval {
            tapTimes.removeAll()
        }
        tapTimes.append(now)
        tapTimes = Array(tapTimes.suffix(4))

        guard let first = tapTimes.first, let last = tapTimes.last, tapTimes.count >= 2 else { return }
        let averageInterval = last.timeIntervalSince(first) / Double(tapTimes.count - 1)
        guard averageInterval > 0 else { return }
        setBPM(Int((60 / averageInterval).rounded()))
    }

    private func runVisualTicks() async {
        guard isPlaying else {
            currentBeat = nil
            return
        }
        var beat = 0
        while !Task.isCancelled {
            currentBeat = beat
            try? await Task.sleep(for: .seconds(60.0 / Double(bpm)))
            beat = (beat + 1) % max(beatSounds.count, 1)
        }
    }
}

// MARK: - Supporting views & UI state

private struct TickKey: Equatable {
    let isPlaying: Bool
    let bpm: Int
    let beats: Int
}

private struct BeatBlock: View {
    let sound: BeatSound
    let isCurrent: Bool
    let number: Int
    let accentHeight: CGFloat
    let maxWidth: CGFloat

    var body: some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: maxWidth > 60 ? 14 : 8)
                .fill(fill)
                .overlay {
                    RoundedRectangle(cornerRadius: maxWidth > 60 ? 14 : 8)
                        .strokeBorder(Color.accentColor.opacity(sound == .silent ? 0.5 : 0), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                }
                .frame(height: height)
                .scaleEffect(isCurrent ? 1.06 : 1, anchor: .bottom)

            Text("\(number)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: maxWidth)
        .contentShape(Rectangle())
    }

    private var height: CGFloat {
        switch sound {
        case .accent: accentHeight
        case .normal, .silent: accentHeight * 0.58
        }
    }

    private var fill: Color {
        switch sound {
        case .silent: Color.clear
        case .accent, .normal: isCurrent ? Color.accentColor : Color.accentColor.opacity(0.3)
        }
    }
}

private enum BeatSound: Equatable {
    case accent, normal, silent

    var next: BeatSound {
        switch self {
        case .accent: .normal
        case .normal: .silent
        case .silent: .accent
        }
    }

    var label: String {
        switch self {
        case .accent: "Accent"
        case .normal: "Normal"
        case .silent: "Silent"
        }
    }
}

private enum TimeSignature: String, CaseIterable, Identifiable {
    case twoFour, threeFour, fourFour, fiveFour, threeEight, sixEight, nineEight, twelveEight

    var id: Self { self }

    var label: String {
        switch self {
        case .twoFour: "2/4"
        case .threeFour: "3/4"
        case .fourFour: "4/4"
        case .fiveFour: "5/4"
        case .threeEight: "3/8"
        case .sixEight: "6/8"
        case .nineEight: "9/8"
        case .twelveEight: "12/8"
        }
    }

    /// Number of beat blocks. In x/8 meters every eighth note gets a block.
    private var blockCount: Int {
        switch self {
        case .twoFour: 2
        case .threeFour, .threeEight: 3
        case .fourFour: 4
        case .fiveFour: 5
        case .sixEight: 6
        case .nineEight: 9
        case .twelveEight: 12
        }
    }

    /// Beat 1 is always accented; compound x/8 meters also accent each
    /// dotted-quarter pulse (e.g. beats 1 and 4 in 6/8).
    var defaultBeatSounds: [BeatSound] {
        let compound: Bool = [.sixEight, .nineEight, .twelveEight].contains(self)
        return (0..<blockCount).map { index in
            if index == 0 || (compound && index % 3 == 0) { return .accent }
            return .normal
        }
    }
}

private enum Subdivision: CaseIterable, Identifiable {
    case none, two, three, four

    var id: Self { self }

    var shortLabel: String {
        switch self {
        case .none: "♩"
        case .two: "♫"
        case .three: "3"
        case .four: "4"
        }
    }

    var menuLabel: String {
        switch self {
        case .none: "None"
        case .two: "2 per beat"
        case .three: "3 per beat (triplets)"
        case .four: "4 per beat"
        }
    }
}

#Preview {
    NavigationStack { Metronome() }
}
