import SwiftUI

// UI only. Pitch detection and the audio rules live in the audio coordinator
// (not built yet), so the reading below is a sample and `blockedBy` is passed
// in by the caller (empty until the coordinator exists).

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

    @State private var remainingBlockers: [DetectBlocker] = []
    @State private var showingBlockedPopup = false
    @State private var showingReferencePicker = false

    // Sample reading until the pitch detector exists: A4, +2 cents at the
    // current reference pitch.
    private var reading: TuningReading? {
        let a4 = Pitch(.a, octave: 4).frequency(reference: referenceA4Hz)
        return TuningReading(frequency: a4 * pow(2, 2.0 / 1200), reference: referenceA4Hz)
    }
    private let samplePitchTrace: [CGFloat] = [
        -26, -20, -14, -11, -7, -5, -2, 1, 3, 2, 4, 2
    ]

    private var isListening: Bool { remainingBlockers.isEmpty }
    private var isInTune: Bool { reading?.isInTune ?? false }
    private var cents: Double { reading?.cents ?? 0 }

    private var targetFrequency: Double {
        reading.map { $0.pitch.frequency(reference: referenceA4Hz) } ?? referenceA4Hz
    }

    private var detectedFrequency: Double { reading?.frequency ?? 0 }

    /// Height of everything except the graph, used to let the graph fill the
    /// rest of the screen.
    private var nonGraphHeight: CGFloat { isWide ? 400 : 280 }

    var body: some View {
        FillingScrollView(alignment: .top) { size in
            content(graphHeight: (size.height - nonGraphHeight).clamped(to: 180...(isWide ? 620 : 420)))
        }
        .animation(.default, value: isListening)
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

                Text(isListening ? "\(detectedFrequency.formatted(.number.precision(.fractionLength(1)))) Hz" : "Not listening")
                    .font((isWide ? Font.title : .title3).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(isListening ? "Detected frequency \(detectedFrequency.formatted(.number.precision(.fractionLength(1)))) hertz" : "Not listening")
            }
            .frame(maxWidth: .infinity)

            ZStack {
                PitchGraph(
                    targetFrequency: "\(targetFrequency.formatted(.number.precision(.fractionLength(0...1)))) Hz",
                    sampleCents: isListening ? samplePitchTrace : [],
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

            if isListening {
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
    let sampleCents: [CGFloat]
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

                let points = sampleCents.enumerated().map { index, cents in
                    CGPoint(
                        x: size.width * CGFloat(index) / CGFloat(max(sampleCents.count - 1, 1)),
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
}

#Preview("Blocked by drone and metronome") {
    DetectView(blockedBy: [.drone, .metronome])
}
