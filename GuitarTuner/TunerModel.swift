import AVFoundation
import Observation
import UIKit

@MainActor
@Observable
final class TunerModel {
    enum Status: Equatable {
        case idle
        case listening
        case denied
        case unavailable(String)
    }

    enum StringState: Equatable {
        case idle, detected, inTune, playing
    }

    private(set) var status: Status = .idle
    private(set) var note: Note?
    private(set) var cents: Double = 0
    private(set) var frequency: Double?
    private(set) var level: Double = 0
    private(set) var hasSignal = false
    private(set) var isInTune = false
    private(set) var playingString: GuitarString?

    private let listener = AudioListener()
    private var recentFrequencies: [Double] = []
    private var smoothedCents: Double = 0
    private var currentMidi: Int?
    private var quietBuffers = 0
    private var inTuneBuffers = 0
    private var toneTask: Task<Void, Never>?

    func start() async {
        guard status == .idle else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            status = .denied
            return
        }
        listener.onReading = { [weak self] reading in
            Task { @MainActor [weak self] in self?.ingest(reading) }
        }
        do {
            try listener.start()
            status = .listening
            UIApplication.shared.isIdleTimerDisabled = true
        } catch {
            status = .unavailable(error.localizedDescription)
        }

        #if DEBUG
        // Demo hook for automated verification: -demo-tone <string id>
        // exercises the same path as tapping a string button.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-demo-tone"),
           arguments.indices.contains(index + 1),
           let stringID = Int(arguments[index + 1]),
           let string = GuitarString.standard.first(where: { $0.id == stringID }) {
            toggleTone(for: string)
        }
        #endif
    }

    /// The string lit up in the picker: the one being played as a reference
    /// tone, or the closest to the detected pitch.
    var highlightedString: GuitarString? {
        if let playingString { return playingString }
        guard hasSignal, let frequency else { return nil }
        return GuitarString.standard.min {
            abs(log2($0.note.frequency / frequency)) < abs(log2($1.note.frequency / frequency))
        }
    }

    func state(for string: GuitarString) -> StringState {
        if playingString == string { return .playing }
        guard highlightedString == string else { return .idle }
        return isInTune ? .inTune : .detected
    }

    func toggleTone(for string: GuitarString) {
        toneTask?.cancel()
        toneTask = nil
        if playingString == string {
            playingString = nil
            listener.setTone(on: false)
        } else {
            playingString = string
            listener.setTone(frequency: string.note.frequency, on: true)
            toneTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, let self else { return }
                self.playingString = nil
                self.listener.setTone(on: false)
            }
        }
    }

    private func ingest(_ reading: PitchReading) {
        level = level * 0.7 + min(1, reading.level * 9) * 0.3

        if let raw = reading.frequency, reading.clarity > 0.5 {
            quietBuffers = 0
            recentFrequencies.append(raw)
            if recentFrequencies.count > 5 { recentFrequencies.removeFirst() }
            let median = recentFrequencies.sorted()[recentFrequencies.count / 2]
            let (nearest, rawCents) = Note.nearest(to: median)
            if nearest.midi != currentMidi {
                // New note: snap rather than glide the needle across.
                currentMidi = nearest.midi
                smoothedCents = rawCents
            } else {
                smoothedCents += (rawCents - smoothedCents) * 0.35
            }
            note = nearest
            cents = smoothedCents
            frequency = median
            hasSignal = true
            inTuneBuffers = abs(smoothedCents) <= 5 ? inTuneBuffers + 1 : 0
            isInTune = inTuneBuffers >= 4
        } else {
            quietBuffers += 1
            guard quietBuffers > 12, hasSignal || note != nil else { return }
            hasSignal = false
            isInTune = false
            inTuneBuffers = 0
            currentMidi = nil
            recentFrequencies.removeAll()
            note = nil
            frequency = nil
            cents = 0
        }
    }
}
