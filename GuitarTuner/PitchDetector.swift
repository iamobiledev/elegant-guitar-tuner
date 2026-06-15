import Accelerate
import Foundation

/// A single pitch reading produced by the detector.
struct PitchEstimate {
    /// Detected fundamental frequency in Hz.
    let frequency: Double
    /// 0...1, how confidently periodic the signal is.
    let clarity: Double
}

/// YIN pitch detector (de Cheveigné & Kawahara, 2002).
///
/// Computes the cumulative mean normalized difference function over the
/// sample window, takes the first dip below the threshold, and refines the
/// lag with parabolic interpolation.
struct PitchDetector {
    let sampleRate: Double
    var minFrequency: Double = 50
    var maxFrequency: Double = 1200
    var threshold: Float = 0.22

    func estimate(from samples: [Float]) -> PitchEstimate? {
        let count = samples.count
        let tauMin = max(2, Int(sampleRate / maxFrequency))
        let tauMax = min(count / 2, Int(sampleRate / minFrequency))
        guard tauMax > tauMin + 2 else { return nil }
        let window = count - tauMax
        guard window >= tauMax else { return nil }

        // Difference function d(tau) over the window, vectorized per lag.
        var difference = [Float](repeating: 0, count: tauMax + 1)
        var scratch = [Float](repeating: 0, count: window)
        samples.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            for tau in 1...tauMax {
                vDSP_vsub(base + tau, 1, base, 1, &scratch, 1, vDSP_Length(window))
                var sum: Float = 0
                vDSP_svesq(scratch, 1, &sum, vDSP_Length(window))
                difference[tau] = sum
            }
        }

        // Cumulative mean normalized difference.
        var normalized = [Float](repeating: 1, count: tauMax + 1)
        var runningSum: Float = 0
        for tau in 1...tauMax {
            runningSum += difference[tau]
            normalized[tau] = runningSum > 0 ? difference[tau] * Float(tau) / runningSum : 1
        }

        // First dip below the threshold, walked to its local minimum;
        // fall back to the global minimum if it is convincing enough.
        var tauEstimate = -1
        var tau = tauMin
        while tau <= tauMax {
            if normalized[tau] < threshold {
                while tau + 1 <= tauMax && normalized[tau + 1] < normalized[tau] { tau += 1 }
                tauEstimate = tau
                break
            }
            tau += 1
        }
        if tauEstimate < 0 {
            var minValue: Float = .greatestFiniteMagnitude
            var minTau = -1
            for tau in tauMin...tauMax where normalized[tau] < minValue {
                minValue = normalized[tau]
                minTau = tau
            }
            guard minValue < 0.3, minTau > 0 else { return nil }
            tauEstimate = minTau
        }

        // Subharmonic guard: background rumble mixed with the tone makes the
        // dip at an integer multiple of the true period deeper than the dip
        // at the period itself. While a divisor of the chosen lag also has a
        // convincing dip, prefer the shorter lag.
        var demoted = true
        while demoted {
            demoted = false
            for divisor in 2...6 {
                let candidate = Int((Double(tauEstimate) / Double(divisor)).rounded())
                guard candidate >= tauMin else { break }
                var localTau = candidate
                var localValue = normalized[candidate]
                for tau in max(tauMin, candidate - 3)...min(tauMax, candidate + 3)
                where normalized[tau] < localValue {
                    localValue = normalized[tau]
                    localTau = tau
                }
                if localValue < 0.55, localValue < normalized[tauEstimate] + 0.5 {
                    tauEstimate = localTau
                    demoted = true
                    break
                }
            }
        }

        // Parabolic interpolation around the dip for sub-sample precision,
        // on the raw difference function: the normalization tilt would bias
        // the fit (YIN paper, step 5).
        var refinedTau = Double(tauEstimate)
        if tauEstimate > tauMin && tauEstimate < tauMax {
            let alpha = Double(difference[tauEstimate - 1])
            let beta = Double(difference[tauEstimate])
            let gamma = Double(difference[tauEstimate + 1])
            let denominator = 2 * (alpha - 2 * beta + gamma)
            if abs(denominator) > .ulpOfOne {
                refinedTau += min(1, max(-1, (alpha - gamma) / denominator))
            }
        }

        let frequency = sampleRate / refinedTau
        guard frequency >= minFrequency, frequency <= maxFrequency else { return nil }

        // Clarity reflects how periodic the signal is overall, judged by the
        // deepest dip in the lag range — a reading rescued from a subharmonic
        // is still a confident reading.
        var deepest: Float = 1
        for tau in tauMin...tauMax where normalized[tau] < deepest {
            deepest = normalized[tau]
        }
        return PitchEstimate(
            frequency: frequency,
            clarity: Double(max(0, min(1, 1 - deepest)))
        )
    }
}
