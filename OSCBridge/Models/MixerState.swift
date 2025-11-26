import Foundation
import Observation

/// State for TotalMix FX mixer values received via OSC
@Observable
final class MixerState {
    // Connection
    var isConnected = false
    var connectionError: String?

    // Current bus selection
    var currentBus: TotalMixBus = .input

    // Channel volumes (0.0 to 1.0, maps to dB in TotalMix)
    var channelVolumes: [Float] = Array(repeating: 0.75, count: 24)

    // Channel mutes
    var channelMutes: [Bool] = Array(repeating: false, count: 24)

    // Channel solos
    var channelSolos: [Bool] = Array(repeating: false, count: 24)

    // Channel pans (-1.0 to 1.0, centre = 0.0)
    var channelPans: [Float] = Array(repeating: 0.0, count: 24)

    // Master volume
    var masterVolume: Float = 0.75

    // Current bank offset (for channels beyond 1-8)
    var bankOffset: Int = 0

    // Last received OSC message (for debugging)
    var lastOSCMessage: String?

    /// Get volume for visible channel (factoring in bank offset)
    func visibleVolume(at index: Int) -> Float {
        let actualIndex = bankOffset + index
        guard actualIndex >= 0 && actualIndex < channelVolumes.count else { return 0.0 }
        return channelVolumes[actualIndex]
    }

    /// Set volume for visible channel
    func setVisibleVolume(at index: Int, value: Float) {
        let actualIndex = bankOffset + index
        guard actualIndex >= 0 && actualIndex < channelVolumes.count else { return }
        channelVolumes[actualIndex] = value
    }
}

enum TotalMixBus: String, CaseIterable, Identifiable {
    case input = "Input"
    case playback = "Playback"
    case output = "Output"

    var id: String { rawValue }

    var oscAddress: String {
        switch self {
        case .input: return "/1/busInput"
        case .playback: return "/1/busPlayback"
        case .output: return "/1/busOutput"
        }
    }
}
