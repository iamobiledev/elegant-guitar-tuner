import SwiftUI

/// The six standard-tuning strings as glass buttons. The one nearest the
/// detected pitch lights up; tapping a string plays its reference tone.
struct StringRow: View {
    var model: TunerModel

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(GuitarString.standard) { string in
                    StringButton(
                        string: string,
                        state: model.state(for: string),
                        accent: model.accentColor
                    ) {
                        model.toggleTone(for: string)
                    }
                }
            }
        }
    }
}

private struct StringButton: View {
    let string: GuitarString
    let state: TunerModel.StringState
    let accent: Color
    let action: () -> Void

    private var isLit: Bool { state != .idle }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(string.note.letter)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(isLit ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                Group {
                    if state == .playing {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .symbolEffect(.variableColor.iterative, options: .repeating)
                    } else {
                        Text("\(string.note.octave)")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                    }
                }
                .foregroundStyle(isLit ? AnyShapeStyle(.white.opacity(0.75)) : AnyShapeStyle(.tertiary))
            }
            .frame(width: 50, height: 50)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(glass, in: .circle)
        .scaleEffect(isLit ? 1.07 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: state)
        .accessibilityLabel("\(string.note.name)\(string.note.octave) string")
        .accessibilityHint("Plays a reference tone")
    }

    private var glass: Glass {
        switch state {
        case .idle: return .regular.interactive()
        case .detected: return .regular.tint(accent.opacity(0.35)).interactive()
        case .inTune: return .regular.tint(.green.opacity(0.45)).interactive()
        case .playing: return .regular.tint(.teal.opacity(0.45)).interactive()
        }
    }
}
