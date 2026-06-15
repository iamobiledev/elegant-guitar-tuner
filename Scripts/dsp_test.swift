// Standalone check of the YIN detector against synthesized guitar-like tones.
// Build: swiftc -O -o /tmp/dsp_test GuitarTuner/PitchDetector.swift Scripts/dsp_test.swift
import Foundation

@main
struct DSPTest {
    static func main() {
        let sampleRate = 48_000.0
        let detector = PitchDetector(sampleRate: sampleRate)
        let cases: [(name: String, frequency: Double)] = [
            ("E2        ", 82.41),
            ("A2        ", 110.00),
            ("D3        ", 146.83),
            ("G3        ", 196.00),
            ("B3        ", 246.94),
            ("E4        ", 329.63),
            ("A4        ", 440.00),
            ("E2 -30c   ", 82.41 * pow(2, -30.0 / 1200)),
            ("A2 +20c   ", 110.00 * pow(2, 20.0 / 1200)),
        ]
        var failures = 0
        for testCase in cases {
            var samples = [Float](repeating: 0, count: 4096)
            for i in samples.indices {
                let w = 2 * Double.pi * testCase.frequency * Double(i) / sampleRate
                // Plucked-string-ish: fundamental plus strong harmonics.
                let v = sin(w) + 0.55 * sin(2 * w + 0.3) + 0.30 * sin(3 * w + 1.1) + 0.15 * sin(4 * w + 2.0)
                samples[i] = Float(v * 0.4)
            }
            guard let estimate = detector.estimate(from: samples) else {
                print("FAIL \(testCase.name): no pitch detected")
                failures += 1
                continue
            }
            let centsError = 1200 * log2(estimate.frequency / testCase.frequency)
            let ok = abs(centsError) < 3
            if !ok { failures += 1 }
            print(String(
                format: "%@ %@ expected %7.2f Hz  got %7.2f Hz  (%+5.2f cents, clarity %.2f)",
                ok ? "PASS" : "FAIL", testCase.name, testCase.frequency, estimate.frequency, centsError, estimate.clarity
            ))
        }

        // A high tone over low-frequency room rumble must not collapse to the
        // shared subharmonic period (this is the YIN failure the divisor
        // guard exists for).
        for (name, freq, rumble) in [("E4 + rumble", 329.63, 63.0), ("A4 + rumble", 440.0, 48.0)] {
            var samples = [Float](repeating: 0, count: 4096)
            for i in samples.indices {
                let t = Double(i) / sampleRate
                let v = sin(2 * .pi * freq * t) + 0.45 * sin(2 * .pi * rumble * t + 0.7)
                samples[i] = Float(v * 0.4)
            }
            // Bar is note-identity, not cents precision: a -7 dB interferer
            // physically shifts the dip within one window; the app's HPF and
            // median smoothing absorb the remainder.
            let estimate = detector.estimate(from: samples)
            if let estimate, abs(1200 * log2(estimate.frequency / freq)) < 15 {
                print(String(format: "PASS %@  got %7.2f Hz", name, estimate.frequency))
            } else {
                let got = estimate.map { String(format: "%.2f Hz (clarity %.2f)", $0.frequency, $0.clarity) } ?? "nil"
                print("FAIL \(name): expected ~\(freq) Hz, got \(got)")
                failures += 1
            }
        }

        // Noise must not register as a confident pitch.
        let noise = (0..<4096).map { _ in Float.random(in: -0.3...0.3) }
        if let bogus = detector.estimate(from: noise), bogus.clarity > 0.5 {
            print("FAIL noise: detected \(bogus.frequency) Hz with clarity \(bogus.clarity)")
            failures += 1
        } else {
            print("PASS noise      no confident pitch")
        }

        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("All DSP checks passed.")
    }
}
