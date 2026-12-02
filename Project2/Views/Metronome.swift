import SwiftUI

// Settings and playback live in the audio coordinator, so the Metronome keeps
// playing (and the beat blocks keep moving) across tab changes.

struct Metronome: View {
    @Environment(AudioCoordinator.self) private var audio
    @State private var tapTempo = TapTempo()
    @Environment(\.isWideLayout) private var isWide

    private var settings: MetronomeSettings { audio.metronome }
    private var beatSounds: [BeatSound] { settings.beatSounds }
    private var bpm: Int { settings.bpm }
    private var isPlaying: Bool { audio.isMetronomePlaying }
    private var currentBeat: Int? { audio.metronomeBeat }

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

                    if let problem = audio.playbackProblem, problem == .metronomeUnavailable {
                        Text(problem.message)
                            .font(isWide ? .callout : .caption)
                            .foregroundStyle(.red)
                    }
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
                    .onTapGesture { cycleBeatSound(index) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Beat \(index + 1)")
                    .accessibilityValue(beatSounds[index].label)
                    .accessibilityHint("Double tap to change the beat sound")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { cycleBeatSound(index) }
            }
        }
        .frame(height: areaHeight, alignment: .bottom)
        .animation(.easeOut(duration: 0.12), value: currentBeat)
        .animation(.spring(duration: 0.25), value: beatSounds)
    }

    private var playButton: some View {
        Button {
            isPlaying ? audio.stopMetronome() : audio.startMetronome()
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
            Picker("Time signature", selection: binding(\.timeSignature)) {
                ForEach(TimeSignature.allCases) { signature in
                    Text(signature.label).tag(signature)
                }
            }
        } label: {
            controlLabel(title: "Time", value: settings.timeSignature.label)
        }
        .accessibilityLabel("Time signature, \(settings.timeSignature.label)")
    }

    private var subdivisionMenu: some View {
        Menu {
            Picker("Subdivision", selection: binding(\.subdivision)) {
                ForEach(Subdivision.allCases) { option in
                    Text(option.menuLabel).tag(option)
                }
            }
        } label: {
            controlLabel(title: "Subdivision", value: settings.subdivision.shortLabel)
        }
        .accessibilityLabel("Subdivision, \(settings.subdivision.menuLabel)")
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
                .disabled(bpm <= MetronomeSettings.tempoRange.lowerBound)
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
                .disabled(bpm >= MetronomeSettings.tempoRange.upperBound)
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

    /// A binding to one Metronome setting (the settings clamp and reset
    /// themselves, e.g. a new time signature resets the beat sounds).
    private func binding<Value>(_ keyPath: WritableKeyPath<MetronomeSettings, Value>) -> Binding<Value> {
        Binding(get: { audio.metronome[keyPath: keyPath] }, set: { audio.metronome[keyPath: keyPath] = $0 })
    }

    private func cycleBeatSound(_ index: Int) {
        audio.metronome.beatSounds[index] = beatSounds[index].next
    }

    private func setBPM(_ value: Int) {
        withAnimation { audio.metronome.bpm = value }
    }

    private func registerTap() {
        if let tapped = tapTempo.tap(at: ProcessInfo.processInfo.systemUptime) {
            setBPM(tapped)
        }
    }
}

// MARK: - Supporting views & UI state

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

#Preview {
    NavigationStack { Metronome() }
        .environment(AudioCoordinator.forPreview())
}
