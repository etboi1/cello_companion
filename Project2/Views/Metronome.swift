import SwiftUI

// Settings and playback live in the audio coordinator, so the Metronome keeps
// playing (and the beat blocks keep moving) across tab changes.

struct Metronome: View {
    @Environment(AudioCoordinator.self) private var audio
    @State private var tapTempo = TapTempo()
    /// The tempo field's text while typing.
    @State private var tempoText = ""
    @FocusState private var isTypingTempo: Bool
    /// Shown under the controls after typing an out-of-range or invalid tempo.
    @State private var tempoMessage: (text: String, isError: Bool)?
    @Environment(\.isWideLayout) private var isWide
    @Environment(\.isShortLayout) private var isShort

    private var settings: MetronomeSettings { audio.metronome }
    private var beatSounds: [BeatSound] { settings.beatSounds }
    private var bpm: Int { settings.bpm }
    private var isPlaying: Bool { audio.isMetronomePlaying }
    private var currentBeat: Int? { audio.metronomeBeat }

    var body: some View {
        Group {
            if isShort {
                sideBySide
            } else {
                stacked
            }
        }
        .themedScreen(title: "Metronome")
    }

    /// Landscape on a phone: beat blocks and Start on the left, the controls
    /// on the right.
    private var sideBySide: some View {
        GeometryReader { geometry in
            HStack(spacing: 24) {
                VStack(spacing: 12) {
                    beatBlocks(areaHeight: (geometry.size.height - 76).clamped(to: 60...240))
                    playButton
                    metronomeProblem
                }
                .frame(maxWidth: .infinity)

                controls
                    .frame(width: 340)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var metronomeProblem: some View {
        if let problem = audio.playbackProblem, problem == .metronomeUnavailable {
            Text(problem.message)
                .font(isWide ? .callout : .caption)
                .foregroundStyle(Theme.sharp)
        }
    }

    private var stacked: some View {
        VStack(spacing: 0) {
            FillingScrollView { size in
                // Beat blocks take whatever height the play button and caption
                // leave, within limits.
                let blockArea = (size.height - (isWide ? 260 : 190)).clamped(to: 90...(isWide ? 340 : 200))

                VStack(spacing: isWide ? 40 : 28) {
                    beatBlocks(areaHeight: blockArea)

                    Text("Tap a beat to change its sound")
                        .font(isWide ? .callout : .caption)
                        .foregroundStyle(Theme.secondaryText)

                    playButton

                    metronomeProblem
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
        .foregroundStyle(Theme.background)
        .buttonBorderShape(.capsule)
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 8) {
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
            tempoNote
        }
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isTypingTempo = false }
                    .fontWeight(.semibold)
            }
        }
        #endif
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
        .plainMenuStyle()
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
        .plainMenuStyle()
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
                TextField("Tempo", text: $tempoText)
                    .font(Theme.display(size: isWide ? 34 : 26).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.plain)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .focused($isTypingTempo)
                    .onSubmit(applyTypedTempo)
                    .accessibilityLabel("Tempo, beats per minute")
                    .accessibilityValue("\(bpm)")
                    .accessibilityHint("Type a tempo from 30 to 300")
                Text(isTypingTempo ? "Type a tempo" : "BPM")
                    .font(isWide ? .footnote : .caption2)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity)

            tempoButton(symbol: "plus", change: 1)
                .disabled(bpm >= MetronomeSettings.tempoRange.upperBound)
                .accessibilityLabel("Increase tempo")
        }
        .frame(height: controlHeight)
        .frame(maxWidth: .infinity)
        .themedCard()
        .overlay {
            if isTypingTempo {
                RoundedRectangle(cornerRadius: Theme.cornerRadius).strokeBorder(Theme.accent, lineWidth: 2)
            }
        }
        .onAppear {
            tempoText = "\(bpm)"
            // The Mac focuses the first text field when a window opens; the
            // tempo shouldn't start out being typed into.
            DispatchQueue.main.async { isTypingTempo = false }
        }
        .onChange(of: bpm) { if !isTypingTempo { tempoText = "\(bpm)" } }
        .onChange(of: isTypingTempo) { _, typing in
            if typing {
                tempoMessage = nil
            } else {
                applyTypedTempo()
            }
        }
    }

    /// Uses the typed tempo: as is in range, clamped (with a note) outside it,
    /// or ignored (with a note) if it isn't a whole number.
    private func applyTypedTempo() {
        isTypingTempo = false
        guard tempoText != "\(bpm)" else { return }
        let entry = TempoEntry(tempoText)
        if let typed = entry.bpm { setBPM(typed) }
        tempoText = "\(audio.metronome.bpm)"
        if let message = entry.message {
            withAnimation { tempoMessage = (message, entry == .rejected) }
        }
    }

    private var tempoNote: some View {
        Group {
            if let tempoMessage {
                Label(tempoMessage.text, systemImage: tempoMessage.isError ? "exclamationmark.circle" : "info.circle")
                    .font(.footnote)
                    .foregroundStyle(tempoMessage.isError ? Theme.sharp : Theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                    .task {
                        try? await Task.sleep(for: .seconds(5))
                        withAnimation { self.tempoMessage = nil }
                    }
            }
        }
    }

    private var controlHeight: CGFloat { isWide ? 92 : (isShort ? 54 : 64) }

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
                .font(Theme.display(size: isWide ? 34 : 24))
            Text(title)
                .font(isWide ? .footnote : .caption2)
                .foregroundStyle(Theme.secondaryText)
        }
        .foregroundStyle(Theme.primaryText)
        .frame(maxWidth: .infinity)
        .frame(height: controlHeight)
        .themedCard()
        .contentShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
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
                        .strokeBorder(Theme.accent.opacity(sound == .silent ? 0.5 : 0), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                }
                .frame(height: height)
                .scaleEffect(isCurrent ? 1.06 : 1, anchor: .bottom)

            Text("\(number)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.secondaryText)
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
        case .accent, .normal: isCurrent ? Theme.accent : Theme.accent.opacity(0.3)
        }
    }
}

#Preview {
    NavigationStack { Metronome() }
        .environment(AudioCoordinator.forPreview())
}
