import Foundation
import Observation

/// Main controller that bridges MIDI and OSC services
@Observable
final class BridgeController: @unchecked Sendable {
    let midiService = MIDIService()
    let oscService = OSCService()

    // Reference to app state (set during init)
    private weak var appState: AppState?

    // Throttle tracking (send immediately, then limit rate)
    private var lastFaderSendTime: [Int: Date] = [:]
    private let minSendInterval: TimeInterval = 0.015 // 15ms minimum between sends per fader

    // Prevent feedback loops
    private var ignoreMIDIFaders: Set<Int> = []
    private var ignoreOSCChannels: Set<Int> = []
    private let feedbackPreventionWindow: TimeInterval = 0.03 // 30ms

    init() {
        setupCallbacks()
    }

    /// Configure with app state
    func configure(with state: AppState) {
        self.appState = state

        // Apply configuration
        oscService.configure(
            host: state.config.oscHostAddress,
            sendPort: state.config.oscSendPort,
            receivePort: state.config.oscReceivePort
        )
    }

    /// Start all services
    func start() async {
        // Start OSC
        do {
            try await oscService.start()
            appState?.mixer.isConnected = true
            appState?.log("OSC service started", type: .osc)
        } catch {
            appState?.mixer.connectionError = error.localizedDescription
            appState?.log("OSC error: \(error.localizedDescription)", type: .error)
        }

        // Connect MIDI
        if let deviceName = appState?.config.preferredMIDIDeviceName {
            do {
                try await midiService.connect(to: deviceName)
                appState?.device.isConnected = true
                appState?.device.deviceName = midiService.connectedDeviceName
                appState?.log("MIDI connected: \(midiService.connectedDeviceName ?? "Unknown")", type: .midi)
            } catch {
                appState?.device.connectionError = error.localizedDescription
                appState?.log("MIDI error: \(error.localizedDescription)", type: .error)
            }
        }
    }

    /// Stop all services
    func stop() {
        midiService.disconnect()
        oscService.stop()
        appState?.device.isConnected = false
        appState?.mixer.isConnected = false
    }

    /// Sync Faderport to current profile state
    /// Call this when profile changes to update fader positions and button states
    func syncFaderportToProfile() {
        guard let profile = appState?.profile.currentProfile else {
            appState?.log("No profile to sync", type: .warning)
            return
        }

        appState?.log("Syncing Faderport to profile: \(profile.name)", type: .info)

        // Request current state from TotalMix by selecting the bus
        // This will trigger TotalMix to send feedback for all channels
        oscService.send(address: profile.bus.oscAddress, value: 1.0)

        // For each fader, send the current known volume to the Faderport
        for mapping in profile.faderMappings {
            let channelIndex = profile.startChannel - 1 + mapping.faderIndex

            // Get current volume from mixer state (if available)
            if channelIndex >= 0 && channelIndex < (appState?.mixer.channelVolumes.count ?? 0) {
                let volume = appState?.mixer.channelVolumes[channelIndex] ?? 0.75

                // Prevent feedback loop
                ignoreMIDIFaders.insert(mapping.faderIndex)

                // Send fader position to Faderport
                midiService.sendFaderPosition(fader: mapping.faderIndex, value: volume)

                // Update device state
                appState?.device.updateFader(mapping.faderIndex, value: volume)
            }
        }

        // Update mute/solo states and LEDs
        for buttonMapping in profile.buttonMappings {
            let channelIndex = profile.startChannel - 1 + buttonMapping.channelIndex

            if channelIndex >= 0 {
                if buttonMapping.buttonType == "mute" && channelIndex < (appState?.mixer.channelMutes.count ?? 0) {
                    let muted = appState?.mixer.channelMutes[channelIndex] ?? false
                    appState?.device.muteStates[buttonMapping.channelIndex] = muted
                    midiService.sendButtonLED(button: .mute, channel: buttonMapping.channelIndex, on: muted)
                } else if buttonMapping.buttonType == "solo" && channelIndex < (appState?.mixer.channelSolos.count ?? 0) {
                    let soloed = appState?.mixer.channelSolos[channelIndex] ?? false
                    appState?.device.soloStates[buttonMapping.channelIndex] = soloed
                    midiService.sendButtonLED(button: .solo, channel: buttonMapping.channelIndex, on: soloed)
                }
            }
        }

        // Clear feedback prevention after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.ignoreMIDIFaders.removeAll()
        }
    }

    // MARK: - Callback Setup

    private func setupCallbacks() {
        // MIDI -> OSC callbacks
        midiService.onFaderMove = { [weak self] faderIndex, value in
            self?.handleFaderMove(faderIndex: faderIndex, value: value)
        }

        midiService.onButtonPress = { [weak self] button, pressed in
            self?.handleButtonPress(button: button, pressed: pressed)
        }

        midiService.onMIDIMessage = { [weak self] message in
            self?.appState?.device.lastMIDIMessage = message
            self?.appState?.log(message, type: .midi)
        }

        // OSC -> State callbacks
        oscService.onVolumeChange = { [weak self] channel, value in
            self?.handleOSCVolumeChange(channel: channel, value: value)
        }

        oscService.onMuteChange = { [weak self] channel, muted in
            guard let self else { return }
            self.appState?.mixer.channelMutes[channel] = muted

            // Update Faderport LED if this channel is visible
            let bankOffset = self.appState?.mixer.bankOffset ?? 0
            let faderIndex = channel - bankOffset
            if faderIndex >= 0 && faderIndex < 8 {
                self.appState?.device.muteStates[faderIndex] = muted
                self.midiService.sendButtonLED(button: .mute, channel: faderIndex, on: muted)
            }
        }

        oscService.onSoloChange = { [weak self] channel, soloed in
            guard let self else { return }
            self.appState?.mixer.channelSolos[channel] = soloed

            // Update Faderport LED if this channel is visible
            let bankOffset = self.appState?.mixer.bankOffset ?? 0
            let faderIndex = channel - bankOffset
            if faderIndex >= 0 && faderIndex < 8 {
                self.appState?.device.soloStates[faderIndex] = soloed
                self.midiService.sendButtonLED(button: .solo, channel: faderIndex, on: soloed)
            }
        }

        oscService.onMasterVolumeChange = { [weak self] value in
            self?.appState?.mixer.masterVolume = value
        }

        oscService.onOSCMessage = { [weak self] message in
            self?.appState?.mixer.lastOSCMessage = message
            self?.appState?.log(message, type: .osc)
        }
    }

    // MARK: - MIDI -> OSC Handlers

    private func handleFaderMove(faderIndex: Int, value: Float) {
        // Ensure we're on main thread for UI updates
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            // Skip if we're in a feedback prevention window
            guard !self.ignoreMIDIFaders.contains(faderIndex) else {
                return
            }

            // Update local state immediately
            self.appState?.device.updateFader(faderIndex, value: value)

            // Throttle: check if enough time has passed since last send
            let now = Date()
            if let lastSend = self.lastFaderSendTime[faderIndex],
               now.timeIntervalSince(lastSend) < self.minSendInterval {
                // Too soon, skip this update (next one will send)
                return
            }

            // Send immediately
            self.lastFaderSendTime[faderIndex] = now
            self.sendFaderToOSC(faderIndex: faderIndex, value: value)
        }
    }

    private func sendFaderToOSC(faderIndex: Int, value: Float) {
        guard let profile = appState?.profile.currentProfile else {
            appState?.log("No profile selected, cannot send OSC", type: .warning)
            return
        }

        // Find mapping for this fader
        if let mapping = profile.faderMappings.first(where: { $0.faderIndex == faderIndex }) {
            // TotalMix requires bus selection before volume commands
            // Send bus selection first
            oscService.send(address: profile.bus.oscAddress, value: 1.0)

            // Then send volume command
            oscService.send(address: mapping.oscAddress, value: value)

            // Prevent feedback for a short window
            ignoreOSCChannels.insert(faderIndex)
            DispatchQueue.main.asyncAfter(deadline: .now() + feedbackPreventionWindow) { [weak self] in
                self?.ignoreOSCChannels.remove(faderIndex)
            }
        } else {
            appState?.log("No mapping found for fader \(faderIndex)", type: .warning)
        }
    }

    private func handleButtonPress(button: FaderportButton, pressed: Bool) {
        guard pressed else { return } // Only handle press, not release

        // Get current profile for bus selection
        let profile = appState?.profile.currentProfile

        switch button {
        case .mute(let channel):
            // Send bus selection first
            if let bus = profile?.bus {
                oscService.send(address: bus.oscAddress, value: 1.0)
            }
            oscService.toggleMute(channel: channel)
            appState?.device.toggleMute(channel)

            // Update LED state on Faderport
            let newState = appState?.device.muteStates[channel] ?? false
            midiService.sendButtonLED(button: .mute, channel: channel, on: newState)

        case .solo(let channel):
            // Send bus selection first
            if let bus = profile?.bus {
                oscService.send(address: bus.oscAddress, value: 1.0)
            }
            oscService.toggleSolo(channel: channel)
            appState?.device.toggleSolo(channel)

            // Update LED state on Faderport
            let newState = appState?.device.soloStates[channel] ?? false
            midiService.sendButtonLED(button: .solo, channel: channel, on: newState)

        case .bankLeft:
            // Move bank down by 8 channels
            if let offset = appState?.mixer.bankOffset, offset >= 8 {
                appState?.mixer.bankOffset = offset - 8
            }

        case .bankRight:
            // Move bank up by 8 channels
            if let offset = appState?.mixer.bankOffset {
                appState?.mixer.bankOffset = offset + 8
            }

        default:
            break
        }
    }

    // MARK: - OSC -> MIDI Handlers

    private func handleOSCVolumeChange(channel: Int, value: Float) {
        // Update mixer state
        guard channel >= 0 && channel < appState?.mixer.channelVolumes.count ?? 0 else { return }
        appState?.mixer.channelVolumes[channel] = value

        // Skip if we're in a feedback prevention window
        guard !ignoreOSCChannels.contains(channel) else { return }

        // Calculate which fader this maps to (considering bank offset)
        let bankOffset = appState?.mixer.bankOffset ?? 0
        let faderIndex = channel - bankOffset

        // If this channel is visible on a fader, send motor feedback
        if faderIndex >= 0 && faderIndex < 8 {
            // Prevent feedback
            ignoreMIDIFaders.insert(faderIndex)

            // Send to Faderport
            midiService.sendFaderPosition(fader: faderIndex, value: value)

            // Update device state
            appState?.device.updateFader(faderIndex, value: value)

            DispatchQueue.main.asyncAfter(deadline: .now() + feedbackPreventionWindow) { [weak self] in
                self?.ignoreMIDIFaders.remove(faderIndex)
            }
        }
    }
}
