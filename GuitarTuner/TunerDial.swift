import SwiftUI

/// The watch-face dial: an arc of cent ticks around a glass note disc, with a
/// spring-loaded needle pivoting behind it.
struct TunerDial: View {
    var model: TunerModel

    private let dialSize: CGFloat = 332
    private let discSize: CGFloat = 178
    private let tickRadius: CGFloat = 152

    /// ±50 cents maps to ±60 degrees.
    private var needleAngle: Double {
        guard model.hasSignal else { return 0 }
        return max(-50, min(50, model.cents)) * 1.2
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(model.accentColor)
                .frame(width: 230, height: 230)
                .blur(radius: 75)
                .opacity(model.isInTune ? 0.42 : (model.hasSignal ? 0.25 : 0.12))
                .animation(.easeOut(duration: 0.5), value: model.isInTune)

            TickRing(
                cents: model.hasSignal ? model.cents : .nan,
                accent: model.accentColor,
                isInTune: model.isInTune,
                radius: tickRadius
            )

            accidentalLabels

            Capsule()
                .fill(model.hasSignal ? AnyShapeStyle(model.accentColor) : AnyShapeStyle(.white.opacity(0.25)))
                .frame(width: 4.5, height: 46)
                .shadow(color: model.accentColor.opacity(model.hasSignal ? 0.7 : 0), radius: 7)
                .offset(y: -(discSize / 2 + 31))
                .rotationEffect(.degrees(needleAngle))
                .animation(.spring(response: 0.32, dampingFraction: 0.82), value: needleAngle)

            NoteDisc(model: model, size: discSize)
        }
        .frame(width: dialSize, height: dialSize)
        .overlay(alignment: .bottom) {
            frequencyChip.offset(y: -6)
        }
    }

    private var accidentalLabels: some View {
        ZStack {
            Text("♭")
                .rotationEffect(.degrees(74))
                .offset(y: -tickRadius)
                .rotationEffect(.degrees(-74))
            Text("♯")
                .rotationEffect(.degrees(-74))
                .offset(y: -tickRadius)
                .rotationEffect(.degrees(74))
        }
        .font(.system(size: 19, weight: .semibold, design: .rounded))
        .foregroundStyle(.white.opacity(0.35))
    }

    private var frequencyChip: some View {
        Text(model.frequency.map { String(format: "%.1f Hz", $0) } ?? "··· Hz")
            .font(.subheadline.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .opacity(model.hasSignal ? 1 : 0.45)
            .animation(.easeOut(duration: 0.25), value: model.hasSignal)
    }
}

/// 41 capsule ticks spanning −50…+50 cents across 120°.
struct TickRing: View {
    let cents: Double  // .nan when there is no signal
    let accent: Color
    let isInTune: Bool
    let radius: CGFloat

    var body: some View {
        ZStack {
            ForEach(-20...20, id: \.self) { index in
                tick(index)
            }
        }
    }

    private func tick(_ index: Int) -> some View {
        let tickCents = Double(index) * 2.5
        let isZero = index == 0
        let isMajor = index % 4 == 0
        let isActive = !cents.isNaN && abs(tickCents - cents) <= 1.6
        let height: CGFloat = isZero ? 24 : (isMajor ? 15 : 8)

        return Capsule()
            .fill(color(isZero: isZero, isMajor: isMajor, isActive: isActive))
            .frame(width: isZero ? 4 : 2.5, height: height)
            .shadow(color: isActive ? accent.opacity(0.9) : .clear, radius: 4)
            .offset(y: -radius)
            .rotationEffect(.degrees(tickCents * 1.2))
            .animation(.easeOut(duration: 0.12), value: isActive)
    }

    private func color(isZero: Bool, isMajor: Bool, isActive: Bool) -> Color {
        if isActive { return accent }
        if isZero { return isInTune ? .green : .white.opacity(0.9) }
        return .white.opacity(isMajor ? 0.32 : 0.16)
    }
}

/// The central glass disc showing the detected note, octave, and cents.
struct NoteDisc: View {
    var model: TunerModel
    let size: CGFloat

    var body: some View {
        VStack(spacing: 6) {
            noteText
                .frame(height: 86)
            statusLine
        }
        .frame(width: size, height: size)
        .glassEffect(glass, in: .circle)
        .overlay(
            Circle()
                .strokeBorder(
                    model.isInTune ? AnyShapeStyle(Color.green.opacity(0.55)) : AnyShapeStyle(.white.opacity(0.07)),
                    lineWidth: 1.5
                )
        )
        .animation(.easeOut(duration: 0.3), value: model.isInTune)
    }

    private var glass: Glass {
        model.isInTune ? .regular.tint(.green.opacity(0.28)) : .regular
    }

    @ViewBuilder
    private var noteText: some View {
        if let note = model.note {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(note.letter)
                    .font(.system(size: 88, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                if note.isSharp {
                    Text("♯")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(model.accentColor)
                        .baselineOffset(42)
                }
                Text("\(note.octave)")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("—")
                .font(.system(size: 72, weight: .heavy, design: .rounded))
                .foregroundStyle(.quaternary)
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        if model.isInTune {
            HStack(spacing: 5) {
                Image(systemName: "checkmark.circle.fill")
                Text("IN TUNE")
                    .tracking(2)
            }
            .font(.footnote.weight(.bold))
            .foregroundStyle(.green)
        } else if model.hasSignal {
            Text(String(format: "%+.0f¢", model.cents))
                .font(.system(.headline, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(model.accentColor)
        } else {
            Text(model.status == .listening ? "PLUCK A STRING" : " ")
                .font(.caption.weight(.semibold))
                .tracking(2)
                .foregroundStyle(.tertiary)
        }
    }
}
