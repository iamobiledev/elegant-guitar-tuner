import SwiftUI
import UIKit

struct TunerView: View {
    var model: TunerModel

    var body: some View {
        ZStack {
            TunerBackground(glow: model.accentColor, intensity: model.glowIntensity)

            VStack(spacing: 0) {
                header
                Spacer(minLength: 16)
                TunerDial(model: model)
                Spacer(minLength: 16)
                StringRow(model: model)
                    .padding(.bottom, 14)
            }
            .padding(.horizontal, 20)

            statusCard
        }
        .task { await model.start() }
        .sensoryFeedback(.success, trigger: model.isInTune) { _, locked in locked }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "tuningfork")
                    .font(.footnote.weight(.semibold))
                Text("TUNER")
                    .font(.footnote.weight(.semibold))
                    .tracking(4)
            }
            .foregroundStyle(.secondary)

            Spacer()

            Text("A₄ = 440 Hz")
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .glassEffect(.regular, in: .capsule)
        }
        .padding(.top, 6)
    }

    @ViewBuilder
    private var statusCard: some View {
        switch model.status {
        case .denied:
            MessageCard(
                icon: "mic.slash.fill",
                title: "Microphone Access Needed",
                message: "Tuner listens to your guitar to detect its pitch. Allow microphone access in Settings."
            ) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(.green)
            }
        case .unavailable(let message):
            MessageCard(
                icon: "exclamationmark.triangle.fill",
                title: "Audio Unavailable",
                message: message
            ) {
                EmptyView()
            }
        case .idle, .listening:
            EmptyView()
        }
    }
}

struct MessageCard<Actions: View>: View {
    let icon: String
    let title: String
    let message: String
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 38, weight: .medium))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actions()
        }
        .padding(26)
        .frame(maxWidth: 330)
        .glassEffect(.regular, in: .rect(cornerRadius: 30))
    }
}

/// Deep, slowly drifting mesh-gradient backdrop with an accuracy-tinted glow.
struct TunerBackground: View {
    var glow: Color
    var intensity: Double

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5],
                    [Float(0.5 + 0.10 * sin(t * 0.37)), Float(0.42 + 0.07 * cos(t * 0.29))],
                    [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: [
                    Color(red: 0.015, green: 0.02, blue: 0.05),
                    Color(red: 0.03, green: 0.045, blue: 0.11),
                    Color(red: 0.015, green: 0.02, blue: 0.05),
                    Color(red: 0.03, green: 0.05, blue: 0.13),
                    Color(red: 0.075, green: 0.10, blue: 0.24),
                    Color(red: 0.03, green: 0.05, blue: 0.13),
                    Color(red: 0.008, green: 0.01, blue: 0.028),
                    Color(red: 0.02, green: 0.028, blue: 0.065),
                    Color(red: 0.008, green: 0.01, blue: 0.028),
                ]
            )
        }
        .overlay(
            RadialGradient(
                colors: [glow.opacity(0.16 * intensity), .clear],
                center: UnitPoint(x: 0.5, y: 0.36),
                startRadius: 20,
                endRadius: 380
            )
            .animation(.easeOut(duration: 0.6), value: glow)
            .animation(.easeOut(duration: 0.6), value: intensity)
        )
        .ignoresSafeArea()
    }
}

extension TunerModel {
    /// Green when locked in tune, sweeping through amber to red as the pitch
    /// drifts; a quiet indigo when idle.
    var accentColor: Color {
        guard hasSignal else { return Color(red: 0.45, green: 0.55, blue: 0.95) }
        if isInTune { return .green }
        let drift = min(abs(cents) / 40, 1)
        return Color(hue: 0.36 * (1 - drift), saturation: 0.8, brightness: 1)
    }

    var glowIntensity: Double {
        guard status == .listening else { return 0.4 }
        if isInTune { return 1.6 }
        return hasSignal ? 1.0 : 0.55
    }
}
