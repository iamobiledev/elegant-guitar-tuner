import AVFoundation
import Accelerate
import os

/// One processed microphone buffer: the detected pitch (if any) and input level.
struct PitchReading: Sendable {
    let frequency: Double?
    let clarity: Double
    let level: Double
}

enum AudioListenerError: LocalizedError {
    case noInput

    var errorDescription: String? {
        "No microphone input is available on this device."
    }
}

/// Second-order Butterworth high-pass (RBJ biquad). Strips room rumble and
/// handling noise below the low-E fundamental before pitch detection.
struct HighPassFilter {
    private var b0: Float = 1, b1: Float = 0, b2: Float = 0, a1: Float = 0, a2: Float = 0
    private var x1: Float = 0, x2: Float = 0, y1: Float = 0, y2: Float = 0

    init(sampleRate: Double, cutoff: Double) {
        let w0 = 2 * Double.pi * cutoff / sampleRate
        let alpha = sin(w0) / (2 * 0.7071)
        let cosw0 = cos(w0)
        let a0 = 1 + alpha
        b0 = Float((1 + cosw0) / 2 / a0)
        b1 = Float(-(1 + cosw0) / a0)
        b2 = Float((1 + cosw0) / 2 / a0)
        a1 = Float(-2 * cosw0 / a0)
        a2 = Float((1 - alpha) / a0)
    }

    mutating func process(_ samples: inout [Float]) {
        for i in samples.indices {
            let x0 = samples[i]
            let y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = x0
            y2 = y1; y1 = y0
            samples[i] = y0
        }
    }
}

/// Owns the AVAudioEngine: taps the microphone for pitch tracking and hosts a
/// sine source node that plays reference tones for each string.
final class AudioListener: @unchecked Sendable {
    var onReading: (@Sendable (PitchReading) -> Void)?

    private let engine = AVAudioEngine()
    private let queue = DispatchQueue(label: "GuitarTuner.pitch", qos: .userInitiated)
    private var detector: PitchDetector?
    private var highPass: HighPassFilter?
    private var window = [Float]()
    private let windowSize = 4096

    private struct ToneState {
        var frequency = 110.0
        var amplitude = 0.0
        var targetAmplitude = 0.0
        var phase = 0.0
    }
    private let toneState = OSAllocatedUnfairLock(initialState: ToneState())

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
        try session.setActive(true)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw AudioListenerError.noInput
        }
        detector = PitchDetector(sampleRate: format.sampleRate)
        highPass = HighPassFilter(sampleRate: format.sampleRate, cutoff: 55)

        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            self?.enqueue(buffer)
        }
        installToneNode()
        engine.prepare()
        try engine.start()
    }

    func setTone(frequency: Double? = nil, on: Bool) {
        toneState.withLock { state in
            if let frequency { state.frequency = frequency }
            state.targetAmplitude = on ? 1.0 : 0.0
        }
    }

    private func enqueue(_ buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?.pointee else { return }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        queue.async { [weak self] in self?.process(samples) }
    }

    private func process(_ samples: [Float]) {
        var samples = samples
        highPass?.process(&samples)
        window.append(contentsOf: samples)
        if window.count > windowSize { window.removeFirst(window.count - windowSize) }
        guard window.count == windowSize, let detector else { return }

        var rms: Float = 0
        vDSP_rmsqv(window, 1, &rms, vDSP_Length(window.count))

        var frequency: Double?
        var clarity = 0.0
        if rms > 0.0025, let estimate = detector.estimate(from: window) {
            frequency = estimate.frequency
            clarity = estimate.clarity
        }
        onReading?(PitchReading(frequency: frequency, clarity: clarity, level: Double(rms)))
    }

    private func installToneNode() {
        let outputRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let sampleRate = outputRate > 0 ? outputRate : 48_000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        let state = toneState
        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let out = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            state.withLock { tone in
                let step = 2 * Double.pi * tone.frequency / sampleRate
                for frame in 0..<Int(frameCount) {
                    tone.amplitude += (tone.targetAmplitude - tone.amplitude) * 0.0006
                    // A touch of 2nd and 3rd harmonic so the tone sounds string-like.
                    let value = sin(tone.phase) + 0.32 * sin(2 * tone.phase) + 0.12 * sin(3 * tone.phase)
                    out[frame] = Float(value * tone.amplitude * 0.2)
                    tone.phase += step
                    if tone.phase > 2 * .pi { tone.phase -= 2 * .pi }
                }
            }
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
    }
}
