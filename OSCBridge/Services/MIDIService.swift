import Foundation
import Observation
import MIDIKit

/// Service for MIDI communication with Faderport 8
@Observable
final class MIDIService {
    private var midiManager: MIDIManager?
    private var inputConnection: MIDIInputConnection?
    private var outputConnection: MIDIOutputConnection?

    // Callbacks
    var onFaderMove: ((Int, Float) -> Void)?
    var onButtonPress: ((FaderportButton, Bool) -> Void)?
    var onEncoderTurn: ((Int) -> Void)?
    var onConnectionChange: ((Bool, String?) -> Void)?
    var onMIDIMessage: ((String) -> Void)?

    // State
    private(set) var isConnected = false
    private(set) var connectedDeviceName: String?

    init() {
        setupMIDIManager()
    }

    private func setupMIDIManager() {
        midiManager = MIDIManager(
            clientName: "OSCBridge",
            model: "OSCBridge",
            manufacturer: "OSCBridge"
        )

        do {
            try midiManager?.start()
        } catch {
            onConnectionChange?(false, "Failed to start MIDI manager: \(error.localizedDescription)")
        }
    }

    /// Scan for available MIDI devices
    func availableDevices() -> [String] {
        guard let manager = midiManager else { return [] }
        return manager.endpoints.inputs.map { $0.displayName }
    }

    /// Connect to a MIDI device by name
    func connect(to deviceName: String) async throws {
        guard let manager = midiManager else {
            throw MIDIServiceError.managerNotInitialised
        }

        // Find the device
        guard let inputEndpoint = manager.endpoints.inputs.first(where: {
            $0.displayName.contains(deviceName)
        }) else {
            throw MIDIServiceError.deviceNotFound(deviceName)
        }

        // Create input connection
        do {
            try manager.addInputConnection(
                to: .outputs([inputEndpoint]),
                tag: "FaderportInput",
                receiver: .events { [weak self] events in
                    self?.handleMIDIEvents(events)
                }
            )

            isConnected = true
            connectedDeviceName = inputEndpoint.displayName
            onConnectionChange?(true, nil)

        } catch {
            throw MIDIServiceError.connectionFailed(error.localizedDescription)
        }
    }

    /// Disconnect from current device
    func disconnect() {
        midiManager?.remove(.inputConnection, .withTag("FaderportInput"))
        midiManager?.remove(.outputConnection, .withTag("FaderportOutput"))

        isConnected = false
        connectedDeviceName = nil
        onConnectionChange?(false, nil)
    }

    /// Handle incoming MIDI events
    private func handleMIDIEvents(_ events: [MIDIEvent]) {
        for event in events {
            switch event {
            case .pitchBend(let pitchBend):
                handlePitchBend(pitchBend)

            case .noteOn(let noteOn):
                handleNoteOn(noteOn)

            case .noteOff(let noteOff):
                handleNoteOff(noteOff)

            case .cc(let cc):
                handleControlChange(cc)

            default:
                break
            }

            // Log the message
            onMIDIMessage?(event.description)
        }
    }

    /// Handle pitch bend (fader movement)
    private func handlePitchBend(_ pitchBend: MIDIEvent.PitchBend) {
        let channel = Int(pitchBend.channel.intValue)
        let value = Float(pitchBend.value.bipolarUnitIntervalValue + 1.0) / 2.0

        // Faderport sends fader positions on channels 0-7
        if channel >= 0 && channel < 8 {
            onFaderMove?(channel, value)
        }
    }

    /// Handle note on (button press)
    private func handleNoteOn(_ noteOn: MIDIEvent.NoteOn) {
        if let button = FaderportButton(noteNumber: Int(noteOn.note.number.intValue)) {
            onButtonPress?(button, true)
        }
    }

    /// Handle note off (button release)
    private func handleNoteOff(_ noteOff: MIDIEvent.NoteOff) {
        if let button = FaderportButton(noteNumber: Int(noteOff.note.number.intValue)) {
            onButtonPress?(button, false)
        }
    }

    /// Handle control change (encoder, etc.)
    private func handleControlChange(_ cc: MIDIEvent.CC) {
        let controller = cc.controller.number.intValue
        let value = Int(cc.value.midi1Value.intValue)

        // Encoder typically on CC 60
        if controller == 60 {
            // Relative encoding: 1-63 = clockwise, 65-127 = counter-clockwise
            let delta = value < 64 ? value : value - 128
            onEncoderTurn?(delta)
        }
    }

    /// Send fader position to Faderport (for motorised feedback)
    func sendFaderPosition(fader: Int, value: Float) {
        guard isConnected, let manager = midiManager else { return }

        // Convert 0.0-1.0 to pitch bend value
        let pitchBendValue = UInt16(value * 16383)

        // Create pitch bend message
        let event = MIDIEvent.pitchBend(
            value: .init(pitchBendValue),
            channel: UInt4(fader)
        )

        // Send via output connection
        // TODO: Implement output sending when output connection is set up
    }
}

// MARK: - Supporting Types

enum MIDIServiceError: LocalizedError {
    case managerNotInitialised
    case deviceNotFound(String)
    case connectionFailed(String)

    var errorDescription: String? {
        switch self {
        case .managerNotInitialised:
            return "MIDI manager not initialised"
        case .deviceNotFound(let name):
            return "MIDI device not found: \(name)"
        case .connectionFailed(let reason):
            return "Connection failed: \(reason)"
        }
    }
}

/// Faderport button identifiers
enum FaderportButton: Equatable {
    case mute(Int)
    case solo(Int)
    case select(Int)
    case arm
    case bypass
    case touch
    case write
    case read
    case bankLeft
    case bankRight
    case channelLeft
    case channelRight
    case transport(TransportButton)

    enum TransportButton {
        case rewind
        case fastForward
        case stop
        case play
        case record
        case loop
    }

    init?(noteNumber: Int) {
        // Faderport 8 note mappings (approximate, will need refinement)
        switch noteNumber {
        case 16...23: self = .mute(noteNumber - 16)
        case 24...31: self = .solo(noteNumber - 24)
        case 32...39: self = .select(noteNumber - 32)
        case 40: self = .arm
        case 41: self = .bypass
        case 42: self = .touch
        case 43: self = .write
        case 44: self = .read
        case 46: self = .bankLeft
        case 47: self = .bankRight
        case 48: self = .channelLeft
        case 49: self = .channelRight
        case 91: self = .transport(.rewind)
        case 92: self = .transport(.fastForward)
        case 93: self = .transport(.stop)
        case 94: self = .transport(.play)
        case 95: self = .transport(.record)
        case 86: self = .transport(.loop)
        default: return nil
        }
    }
}
