import Foundation
import Observation
import OSCKit

/// Service for OSC communication with TotalMix FX
@Observable
final class OSCService {
    private var client: OSCClient?
    private var server: OSCServer?

    // Configuration
    private var hostAddress: String = "127.0.0.1"
    private var sendPort: Int = 7001
    private var receivePort: Int = 9001

    // Callbacks
    var onVolumeChange: ((Int, Float) -> Void)?
    var onMuteChange: ((Int, Bool) -> Void)?
    var onSoloChange: ((Int, Bool) -> Void)?
    var onMasterVolumeChange: ((Float) -> Void)?
    var onConnectionChange: ((Bool, String?) -> Void)?
    var onOSCMessage: ((String) -> Void)?

    // State
    private(set) var isConnected = false
    private(set) var lastError: String?

    init() {}

    /// Configure OSC ports
    func configure(host: String, sendPort: Int, receivePort: Int) {
        self.hostAddress = host
        self.sendPort = sendPort
        self.receivePort = receivePort
    }

    /// Start OSC client and server
    func start() async throws {
        // Create OSC client for sending
        client = OSCClient()

        // Create OSC server for receiving feedback
        server = OSCServer(port: UInt16(receivePort)) { [weak self] message, _ in
            self?.handleOSCMessage(message)
        }

        do {
            try server?.start()
            isConnected = true
            onConnectionChange?(true, nil)
        } catch {
            lastError = error.localizedDescription
            throw OSCServiceError.serverStartFailed(error.localizedDescription)
        }
    }

    /// Stop OSC communication
    func stop() {
        server?.stop()
        server = nil
        client = nil
        isConnected = false
        onConnectionChange?(false, nil)
    }

    /// Send an OSC message
    func send(address: String, value: Float) {
        guard let client = client else { return }

        let message = OSCMessage(address, values: [value])

        do {
            try client.send(message, to: hostAddress, port: UInt16(sendPort))
            onOSCMessage?("Sent: \(address) \(value)")
        } catch {
            onOSCMessage?("Send error: \(error.localizedDescription)")
        }
    }

    /// Send bus selection command
    func selectBus(_ bus: TotalMixBus) {
        send(address: bus.oscAddress, value: 1.0)
    }

    /// Send volume command for a channel
    func setVolume(channel: Int, value: Float) {
        let address = "/1/volume\(channel + 1)"
        send(address: address, value: value)
    }

    /// Send mute toggle for a channel
    func toggleMute(channel: Int) {
        let address = "/1/mute/\(channel + 1)/1"
        send(address: address, value: 1.0)
    }

    /// Send solo toggle for a channel
    func toggleSolo(channel: Int) {
        let address = "/1/solo/\(channel + 1)/1"
        send(address: address, value: 1.0)
    }

    /// Send master volume command
    func setMasterVolume(_ value: Float) {
        send(address: "/1/mastervolume", value: value)
    }

    /// Handle incoming OSC messages from TotalMix
    private func handleOSCMessage(_ message: OSCMessage) {
        let address = message.addressPattern.stringValue
        onOSCMessage?("Received: \(address) \(message.values)")

        // Parse volume feedback
        if address.hasPrefix("/1/volume") {
            if let channelStr = address.components(separatedBy: "volume").last,
               let channel = Int(channelStr),
               let value = message.values.first as? Float {
                onVolumeChange?(channel - 1, value)
            }
        }

        // Parse mute feedback
        else if address.contains("/mute/") {
            if let parts = parseChannelAddress(address, pattern: "mute"),
               let value = message.values.first as? Float {
                onMuteChange?(parts.channel - 1, value > 0.5)
            }
        }

        // Parse solo feedback
        else if address.contains("/solo/") {
            if let parts = parseChannelAddress(address, pattern: "solo"),
               let value = message.values.first as? Float {
                onSoloChange?(parts.channel - 1, value > 0.5)
            }
        }

        // Parse master volume
        else if address == "/1/mastervolume" || address == "/1/mastervolumeVal" {
            if let value = message.values.first as? Float {
                onMasterVolumeChange?(value)
            }
        }
    }

    /// Parse channel number from OSC address like /1/mute/3/1
    private func parseChannelAddress(_ address: String, pattern: String) -> (channel: Int, row: Int)? {
        let components = address.components(separatedBy: "/")
        guard components.count >= 4,
              components[2] == pattern,
              let channel = Int(components[3]) else {
            return nil
        }
        let row = components.count > 4 ? Int(components[4]) ?? 1 : 1
        return (channel, row)
    }
}

// MARK: - Supporting Types

enum OSCServiceError: LocalizedError {
    case serverStartFailed(String)
    case sendFailed(String)

    var errorDescription: String? {
        switch self {
        case .serverStartFailed(let reason):
            return "Failed to start OSC server: \(reason)"
        case .sendFailed(let reason):
            return "Failed to send OSC message: \(reason)"
        }
    }
}
