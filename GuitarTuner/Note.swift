import Foundation

/// An equal-tempered note identified by its MIDI number (A4 = 69 = 440 Hz).
struct Note: Equatable, Hashable {
    let midi: Int

    static let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

    var name: String { Self.names[((midi % 12) + 12) % 12] }
    var letter: String { String(name.prefix(1)) }
    var isSharp: Bool { name.count > 1 }
    var octave: Int { midi / 12 - 1 }
    var frequency: Double { 440 * pow(2, Double(midi - 69) / 12) }

    /// The nearest note to a frequency, plus the deviation from it in cents.
    static func nearest(to frequency: Double) -> (note: Note, cents: Double) {
        let exact = 69 + 12 * log2(frequency / 440)
        let midi = Int(exact.rounded())
        return (Note(midi: midi), (exact - Double(midi)) * 100)
    }
}

/// One guitar string in standard tuning, numbered 6 (low E) through 1 (high E).
struct GuitarString: Identifiable, Equatable {
    let id: Int
    let note: Note

    static let standard: [GuitarString] = [
        GuitarString(id: 6, note: Note(midi: 40)),  // E2
        GuitarString(id: 5, note: Note(midi: 45)),  // A2
        GuitarString(id: 4, note: Note(midi: 50)),  // D3
        GuitarString(id: 3, note: Note(midi: 55)),  // G3
        GuitarString(id: 2, note: Note(midi: 59)),  // B3
        GuitarString(id: 1, note: Note(midi: 64)),  // E4
    ]
}
