import SwiftUI

// Listens through the audio coordinator while on screen. `blockedBy` is passed
// in by the caller; it's empty until the drone and metronome exist (tickets
// 03, 05) and the blocked popup is wired to the coordinator (ticket 07).

/// What's playing that stops Detect from listening.
enum DetectBlocker: String, CaseIterable {
    case drone, metronome
}

struct DetectView: View {
    /// Playback that's running when Detect opens. While non-empty, Detect
    /// doesn't listen and the "Stop … to tune" popup is shown.
    var blockedBy: [DetectBlocker] = []
    /// Called by the popup's "Go to Drone" button.
    var onGoToDrone: () -> Void = {}

    /// Remembered between launches (device-local setting, per the docs).
    @AppStorage("referenceA4Hz") private var referenceA4Hz = ReferencePitch.default
    @Environment(\.isWideLayout) private var isWide
    @Environment(AudioCoordinator.self) private var audio

    @State private var remainingBlockers: [DetectBlocker] = []
    @State private var showingBlockedPopup = false
    @State private var showingReferencePicker = false

    /// Recent cents offsets for the trace, newest last. Cleared when the
    /// nearest pitch changes.
    @State private var centsTrace: [CGFloat] = []
    private static let traceLength = 40

    private var reading: TuningReading? {
        audio.detectedFrequency.flatMap { TuningReading(frequency: $0, reference: referenceA4Hz) }
    }

    /// What to say under the pitch when there's no reading to show.
    private var statusText: String {
        switch audio.detectStatus {
        case .listening, .off: "Play to tune"
        case .microphoneDenied: "Microphone access is off"
        case .unavailable: "Microphone unavailable"
        }
    }

    private var isListening: Bool { remainingBlockers.isEmpty }
    private var isInTune: Bool { reading?.isInTune ?? false }
    private var cents: Double { reading?.cents ?? 0 }

    private var targetFrequency: Double {
        reading.map { $0.pitch.frequency(reference: referenceA4Hz) } ?? referenceA4Hz
    }

    private var detectedFrequency: Double { reading?.frequency ?? 0 }

    private func recordTrace(_ reading: TuningReading?) {
        guard let reading else { return }
        centsTrace.append(CGFloat(reading.cents))
        if centsTrace.count > Self.traceLength { centsTrace.removeFirst() }
    }

    /// Height of everything except the graph, used to let the graph fill the
    /// rest of the screen.
    private var nonGraphHeight: CGFloat { isWide ? 400 : 280 }

    var body: some View {
        FillingScrollView(alignment: .top) { size in
            content(graphHeight: (size.height - nonGraphHeight).clamped(to: 180...(isWide ? 620 : 420)))
        }
        .animation(.default, value: isListening)
        .task { await audio.detectViewAppeared() }
        .onDisappear {
            audio.detectViewDisappeared()
            centsTrace = []
        }
        .onChange(of: reading?.pitch) { centsTrace = [] }
        .onChange(of: audio.detectedFrequency) { recordTrace(reading) }
        .onAppear {
            // A stored value from an older build could be out of range.
            referenceA4Hz = ReferencePitch.clamped(referenceA4Hz)

            // The popup appears every time Detect opens while something plays.
            remainingBlockers = blockedBy
            showingBlockedPopup = !blockedBy.isEmpty
        }
        .alert(blockedTitle, isPresented: $showingBlockedPopup) {
            Button("Stop & Tune") { remainingBlockers = [] }
            Button("Go to Drone", action: onGoToDrone)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Detect can't listen while the app is playing sound.")
        }
        .sheet(isPresented: $showingReferencePicker) {
            ReferencePitchPicker(referenceA4Hz: $referenceA4Hz)
        }
    }

    private func content(graphHeight: CGFloat) -> some View {
        VStack(spacing: isWide ? 28 : 20) {
            referencePitchButton

            VStack(spacing: 4) {
                Text(isListening ? reading?.pitch.name ?? "–" : "–")
                    .font(.system(size: isWide ? 120 : 64, weight: .semibold, design: .rounded))
                    .foregroundStyle(isListening && isInTune ? Color.green : Color.primary)
                    .contentTransition(.interpolate)
                    .accessibilityLabel(isListening ? reading?.pitch.spokenName ?? "No pitch" : "No pitch")

                Group {
                    if !isListening {
                        Text("Not listening")
                    } else if reading != nil {
                        Text("\(detectedFrequency.formatted(.number.precision(.fractionLength(1)))) Hz")
                            .accessibilityLabel("Detected frequency \(detectedFrequency.formatted(.number.precision(.fractionLength(1)))) hertz")
                    } else {
                        Text(statusText)
                    }
                }
                .font((isWide ? Font.title : .title3).monospacedDigit())
                .foregroundStyle(.secondary)

                #if os(iOS)
                if audio.detectStatus == .microphoneDenied {
                    Button("Allow in Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.subheadline)
                    .padding(.top, 4)
                }
                #endif
            }
            .frame(maxWidth: .infinity)

            ZStack {
                PitchGraph(
                    targetFrequency: "\(targetFrequency.formatted(.number.precision(.fractionLength(0...1)))) Hz",
                    centsTrace: isListening ? centsTrace : [],
                    traceColor: isInTune ? .green : .accentColor,
                    isWide: isWide
                )
                .saturation(isListening ? 1 : 0)
                .opacity(isListening ? 1 : 0.4)

                if !isListening {
                    Button {
                        showingBlockedPopup = true
                    } label: {
                        Label("Start tuning", systemImage: "mic.fill")
                            .font(.headline)
                            .padding(.horizontal, 8)
                            .frame(height: 36)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                }
            }
            .frame(height: graphHeight)

            if isListening, reading != nil {
                HStack(spacing: 8) {
                    Circle()
                        .fill(isInTune ? Color.green : Color.orange)
                        .frame(width: 9, height: 9)

                    Text(isInTune ? "In tune" : (cents > 0 ? "Sharp" : "Flat"))
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text("\(cents >= 0 ? "+" : "−")\(Int(abs(cents).rounded()))¢")
                        .monospacedDigit()
                }
                .font(isWide ? .title2.weight(.semibold) : .headline)
                .foregroundStyle(isInTune ? Color.green : Color.primary)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(isWide ? 32 : 24)
        .frame(maxWidth: isWide ? 960 : 620)
    }

    private var referencePitchButton: some View {
        Button {
            showingReferencePicker = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "tuningfork")
                Text("A4 = \(referenceA4Hz.formatted(.number.precision(.fractionLength(0)))) Hz")
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .font(isWide ? .title3.weight(.medium) : .subheadline.weight(.medium))
            .padding(.horizontal, isWide ? 20 : 14)
            .frame(height: isWide ? 48 : 34)
            .background(Color.secondary.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reference pitch, A4 equals \(Int(referenceA4Hz)) hertz")
        .accessibilityHint("Double tap to change")
    }

    private var blockedTitle: String {
        let names = DetectBlocker.allCases.filter(remainingBlockers.contains).map(\.rawValue)
        return "Stop the \(names.joined(separator: " and ")) to tune"
    }
}

// MARK: - Reference pitch picker

private struct ReferencePitchPicker: View {
    @Binding var referenceA4Hz: Double
    @Environment(\.dismiss) private var dismiss

    private var range: ClosedRange<Double> { ReferencePitch.range }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("\(referenceA4Hz.formatted(.number.precision(.fractionLength(0)))) Hz")
                    .font(.system(size: 48, weight: .semibold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText(value: referenceA4Hz))
                    .accessibilityLabel("A4 equals \(Int(referenceA4Hz)) hertz")

                HStack(spacing: 12) {
                    stepButton("minus", change: -1)
                        .disabled(referenceA4Hz <= range.lowerBound)
                        .accessibilityLabel("Lower reference pitch")

                    Slider(value: $referenceA4Hz, in: range, step: 1) {
                        Text("Reference pitch")
                    } minimumValueLabel: {
                        Text(range.lowerBound.formatted(.number.precision(.fractionLength(0)))).font(.caption).monospacedDigit()
                    } maximumValueLabel: {
                        Text(range.upperBound.formatted(.number.precision(.fractionLength(0)))).font(.caption).monospacedDigit()
                    }

                    stepButton("plus", change: 1)
                        .disabled(referenceA4Hz >= range.upperBound)
                        .accessibilityLabel("Raise reference pitch")
                }

                Button("Reset to 440 Hz") {
                    withAnimation { referenceA4Hz = ReferencePitch.default }
                }
                .disabled(referenceA4Hz == ReferencePitch.default)

                Spacer()
            }
            .padding(24)
            .navigationTitle("Reference Pitch (A4)")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(300)])
    }

    private func stepButton(_ symbol: String, change: Double) -> some View {
        Button {
            withAnimation {
                referenceA4Hz = ReferencePitch.clamped(referenceA4Hz + change)
            }
        } label: {
            Image(systemName: symbol)
                .font(.headline)
                .frame(width: 44, height: 44)
                .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}

private struct PitchGraph: View {
    let targetFrequency: String
    let centsTrace: [CGFloat]
    var traceColor: Color = .accentColor
    var isWide = false

    private let verticalInset: CGFloat = 12

    private var scaleLabels: [ScaleLabel] {
        [
            ScaleLabel(cents: 50, text: "+50¢"),
            ScaleLabel(cents: 25, text: "+25¢"),
            ScaleLabel(cents: 0, text: targetFrequency),
            ScaleLabel(cents: -25, text: "−25¢"),
            ScaleLabel(cents: -50, text: "−50¢")
        ]
    }

    var body: some View {
        HStack(spacing: 12) {
            GeometryReader { geometry in
                ZStack(alignment: .topLeading) {
                    ForEach(scaleLabels) { label in
                        Text(label.text)
                            .font(labelFont(isTarget: label.cents == 0))
                            .monospacedDigit()
                            .foregroundStyle(label.cents == 0 ? Color.primary : Color.secondary)
                            .frame(width: geometry.size.width, alignment: .trailing)
                            .position(
                                x: geometry.size.width / 2,
                                y: yPosition(cents: label.cents, height: geometry.size.height)
                            )
                    }
                }
            }
            .frame(width: isWide ? 96 : 68)

            Canvas { context, size in
                let upperBandY = yPosition(cents: 5, height: size.height)
                let lowerBandY = yPosition(cents: -5, height: size.height)
                let inTuneBand = CGRect(
                    x: 0,
                    y: upperBandY,
                    width: size.width,
                    height: lowerBandY - upperBandY
                )

                context.fill(
                    Path(roundedRect: inTuneBand, cornerRadius: 4),
                    with: .color(.green.opacity(0.16))
                )

                for cents: CGFloat in [50, 25, 0, -25, -50] {
                    let y = yPosition(cents: cents, height: size.height)
                    var gridLine = Path()
                    gridLine.move(to: CGPoint(x: 0, y: y))
                    gridLine.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(
                        gridLine,
                        with: .color(cents == 0 ? Color.primary.opacity(0.4) : Color.secondary.opacity(0.2)),
                        style: cents == 0
                            ? StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                            : StrokeStyle(lineWidth: 1)
                    )
                }

                let points = centsTrace.enumerated().map { index, cents in
                    CGPoint(
                        x: size.width * CGFloat(index) / CGFloat(max(centsTrace.count - 1, 1)),
                        y: yPosition(cents: cents, height: size.height)
                    )
                }

                if let firstPoint = points.first {
                    var trace = Path()
                    trace.move(to: firstPoint)
                    for point in points.dropFirst() {
                        trace.addLine(to: point)
                    }

                    context.stroke(
                        trace,
                        with: .color(traceColor),
                        style: StrokeStyle(lineWidth: isWide ? 4 : 3, lineCap: .round, lineJoin: .round)
                    )

                    if let latestPoint = points.last {
                        let marker = CGRect(
                            x: latestPoint.x - 4,
                            y: latestPoint.y - 4,
                            width: 8,
                            height: 8
                        )
                        context.fill(Path(ellipseIn: marker), with: .color(traceColor))
                    }
                }
            }
            .background(
                Color.secondary.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 14)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pitch history, target \(targetFrequency)")
        }
    }

    private func labelFont(isTarget: Bool) -> Font {
        switch (isWide, isTarget) {
        case (true, true): .body.weight(.semibold)
        case (true, false): .callout
        case (false, true): .caption.weight(.semibold)
        case (false, false): .caption2
        }
    }

    private func yPosition(cents: CGFloat, height: CGFloat) -> CGFloat {
        verticalInset + (0.5 - cents / 100) * (height - verticalInset * 2)
    }
}

private struct ScaleLabel: Identifiable {
    let cents: CGFloat
    let text: String

    var id: CGFloat { cents }
}

#Preview("Listening") {
    DetectView()
        .environment(AudioCoordinator.forPreview())
}

#Preview("Blocked by drone and metronome") {
    DetectView(blockedBy: [.drone, .metronome])
        .environment(AudioCoordinator.forPreview())
}
