import CoreHaptics
import os

/// Custom haptic patterns. For standard feedback (success after sending, selection changes)
/// use SwiftUI's `.sensoryFeedback(_:trigger:)` directly in views.
@MainActor
final class Haptics {
    static let shared = Haptics()

    private let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var engine: CHHapticEngine?
    private let logger = Logger(subsystem: "app.yakin", category: "haptics")

    private init() {}

    /// "Seni düşünüyorum": two heartbeats, each a strong "lub" followed by a softer "dub".
    func playHeartbeat() {
        play(Self.heartbeatEvents)
    }

    // MARK: - Patterns

    static let heartbeatEvents: [CHHapticEvent] = {
        func beat(at time: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                ],
                relativeTime: time
            )
        }
        let cycle: TimeInterval = 0.8
        return (0..<2).flatMap { index -> [CHHapticEvent] in
            let start = Double(index) * cycle
            return [
                beat(at: start, intensity: 1.0, sharpness: 0.35),
                beat(at: start + 0.16, intensity: 0.65, sharpness: 0.2),
            ]
        }
    }()

    // MARK: - Engine

    private func play(_ events: [CHHapticEvent]) {
        guard supportsHaptics else { return }
        do {
            try playOnce(events)
        } catch {
            // The engine can be reset by the system (e.g. after backgrounding). Rebuild once.
            engine = nil
            do {
                try playOnce(events)
            } catch {
                logger.error("Haptic playback failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func playOnce(_ events: [CHHapticEvent]) throws {
        let engine = try engine ?? makeEngine()
        try engine.start()
        let player = try engine.makePlayer(with: CHHapticPattern(events: events, parameters: []))
        try player.start(atTime: CHHapticTimeImmediate)
    }

    private func makeEngine() throws -> CHHapticEngine {
        let engine = try CHHapticEngine()
        engine.playsHapticsOnly = true
        // Stops the engine when idle; `start()` before each pattern brings it back.
        engine.isAutoShutdownEnabled = true
        self.engine = engine
        return engine
    }
}
