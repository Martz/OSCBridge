import Foundation
import Observation

/// State for MIDI device (Faderport 8) connection and values
@Observable
final class DeviceState {
    // Connection
    var isConnected = false
    var deviceName: String?
    var connectionError: String?

    // Fader positions (0.0 to 1.0)
    var faderPositions: [Float] = Array(repeating: 0.0, count: 8)

    // Button states
    var muteStates: [Bool] = Array(repeating: false, count: 8)
    var soloStates: [Bool] = Array(repeating: false, count: 8)
    var selectStates: [Bool] = Array(repeating: false, count: 8)

    // Encoder
    var encoderValue: Int = 0

    // Last received MIDI message (for debugging)
    var lastMIDIMessage: String?

    /// Update fader position from MIDI input
    func updateFader(_ index: Int, value: Float) {
        guard index >= 0 && index < 8 else { return }
        faderPositions[index] = value
    }

    /// Toggle mute state
    func toggleMute(_ index: Int) {
        guard index >= 0 && index < 8 else { return }
        muteStates[index].toggle()
    }

    /// Toggle solo state
    func toggleSolo(_ index: Int) {
        guard index >= 0 && index < 8 else { return }
        soloStates[index].toggle()
    }
}
