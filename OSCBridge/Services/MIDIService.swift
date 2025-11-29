import Foundation
import Observation
import MIDIKit

/// Service for MIDI communication with Faderport 8
@Observable
final class MIDIService: @unchecked Sendable {
    private var midiManager: MIDIManager?
    private var outputConnection: MIDIOutputConnection?

    // Callbacks
    var onFaderMove: (@Sendable (Int, Float) -> Void)?
    var onButtonPress: (@Sendable (FaderportButton, Bool) -> Void)?
    var onEncoderTurn: (@Sendable (Int) -> Void)?
    var onConnectionChange: (@Sendable (Bool, String?) -> Void)?
    var onMIDIMessage: (@Sendable (String) -> Void)?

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

        // Find the output endpoint (Faderport sends MIDI to us)
        guard let outputEndpoint = manager.endpoints.outputs.first(where: {
            $0.displayName.contains(deviceName)
        }) else {
            throw MIDIServiceError.deviceNotFound(deviceName)
        }

        // Find the input endpoint (we send MIDI to Faderport for motorised faders)
        let inputEndpoint = manager.endpoints.inputs.first(where: {
            $0.displayName.contains(deviceName)
        })

        // Create input connection (receive from Faderport)
        do {
            try manager.addInputConnection(
                to: .outputs([outputEndpoint]),
                tag: "FaderportInput",
                receiver: .events { [weak self] events, _, _ in
                    self?.handleMIDIEvents(events)
                }
            )

            // Create output connection (send to Faderport for motorised feedback)
            if let inputEndpoint {
                try manager.addOutputConnection(
                    to: .inputs([inputEndpoint]),
                    tag: "FaderportOutput"
                )
            }

            isConnected = true
            connectedDeviceName = outputEndpoint.displayName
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

            onMIDIMessage?(event.description)
        }
    }

    private func handlePitchBend(_ pitchBend: MIDIEvent.PitchBend) {
        let channel = Int(pitchBend.channel.intValue)
        let value = Float(pitchBend.value.bipolarUnitIntervalValue + 1.0) / 2.0

        if channel >= 0 && channel < 8 {
            onFaderMove?(channel, value)
        }
    }

    private func handleNoteOn(_ noteOn: MIDIEvent.NoteOn) {
        if let button = FaderportButton(noteNumber: Int(noteOn.note.number.intValue)) {
            onButtonPress?(button, true)
        }
    }

    private func handleNoteOff(_ noteOff: MIDIEvent.NoteOff) {
        if let button = FaderportButton(noteNumber: Int(noteOff.note.number.intValue)) {
            onButtonPress?(button, false)
        }
    }

    private func handleControlChange(_ cc: MIDIEvent.CC) {
        let controller = cc.controller.number.intValue
        let value = Int(cc.value.midi1Value.intValue)

        if controller == 60 {
            let delta = value < 64 ? value : value - 128
            onEncoderTurn?(delta)
        }
    }

    /// Send fader position to Faderport (for motorised feedback)
    func sendFaderPosition(fader: Int, value: Float) {
        guard fader >= 0 && fader < 8,
              let manager = midiManager,
              let outputConnection = manager.managedOutputConnections["FaderportOutput"] else {
            return
        }

        // Convert 0.0-1.0 to bipolar -1.0 to 1.0 range for pitch bend
        let bipolarValue = Double(value * 2.0 - 1.0)

        // Create pitch bend event on the corresponding channel
        let pitchBend = MIDIEvent.pitchBend(
            value: .bipolarUnitInterval(bipolarValue),
            channel: UInt4(fader)
        )

        do {
            try outputConnection.send(event: pitchBend)
        } catch {
            onMIDIMessage?("Failed to send fader position: \(error.localizedDescription)")
        }
    }

    /// Send button LED state to Faderport
    /// - Parameters:
    ///   - button: The button type (mute, solo, select)
    ///   - channel: Channel index (0-7)
    ///   - on: Whether the LED should be on
    func sendButtonLED(button: ButtonLEDType, channel: Int, on: Bool) {
        guard channel >= 0 && channel < 8,
              let manager = midiManager,
              let outputConnection = manager.managedOutputConnections["FaderportOutput"] else {
            return
        }

        let noteNumber = button.baseNote + channel

        let event: MIDIEvent
        if on {
            event = .noteOn(
                UInt7(noteNumber),
                velocity: .midi1(127),
                channel: 0
            )
        } else {
            event = .noteOff(
                UInt7(noteNumber),
                velocity: .midi1(0),
                channel: 0
            )
        }

        do {
            try outputConnection.send(event: event)
        } catch {
            onMIDIMessage?("Failed to send button LED: \(error.localizedDescription)")
        }
    }

    /// Button LED types with their base MIDI note numbers
    enum ButtonLEDType {
        case mute   // Notes 16-23
        case solo   // Notes 24-31
        case select // Notes 32-39

        var baseNote: Int {
            switch self {
            case .mute: return 16
            case .solo: return 24
            case .select: return 32
            }
        }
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
enum FaderportButton: Equatable, Sendable {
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

    enum TransportButton: Sendable {
        case rewind
        case fastForward
        case stop
        case play
        case record
        case loop
    }

    init?(noteNumber: Int) {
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
