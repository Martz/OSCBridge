import Foundation
import Observation
import OSCKit

/// Service for OSC communication with TotalMix FX
@Observable
final class OSCService: @unchecked Sendable {
    private var udpClient: OSCUDPClient?
    private var udpServer: OSCUDPServer?

    // Configuration
    private var hostAddress: String = "127.0.0.1"
    private var sendPort: UInt16 = 7001
    private var receivePort: UInt16 = 9001

    // Callbacks
    var onVolumeChange: (@Sendable (Int, Float) -> Void)?
    var onMuteChange: (@Sendable (Int, Bool) -> Void)?
    var onSoloChange: (@Sendable (Int, Bool) -> Void)?
    var onMasterVolumeChange: (@Sendable (Float) -> Void)?
    var onConnectionChange: (@Sendable (Bool, String?) -> Void)?
    var onOSCMessage: (@Sendable (String) -> Void)?

    // State
    private(set) var isConnected = false
    private(set) var lastError: String?

    init() {}

    /// Configure OSC ports
    func configure(host: String, sendPort: Int, receivePort: Int) {
        self.hostAddress = host
        self.sendPort = UInt16(sendPort)
        self.receivePort = UInt16(receivePort)
    }

    /// Start OSC client and server
    func start() async throws {
        // Create UDP client for sending
        udpClient = OSCUDPClient()

        // Create UDP server for receiving
        udpServer = OSCUDPServer(port: receivePort) { [weak self] message, timeTag in
            Task { @MainActor in
                self?.handleOSCMessage(message)
            }
        }

        do {
            try udpServer?.start()
            isConnected = true
            await MainActor.run {
                onConnectionChange?(true, nil)
            }
        } catch {
            lastError = error.localizedDescription
            throw OSCServiceError.serverStartFailed(error.localizedDescription)
        }
    }

    /// Stop OSC communication
    func stop() {
        udpServer?.stop()
        udpServer = nil
        udpClient = nil
        isConnected = false
        onConnectionChange?(false, nil)
    }

    /// Send an OSC message
    func send(address: String, value: Float) {
        guard let client = udpClient else { return }

        let message = OSCMessage(address, values: [value])

        do {
            try client.send(message, to: hostAddress, port: sendPort)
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
    @MainActor
    private func handleOSCMessage(_ message: OSCMessage) {
        let address = message.addressPattern.stringValue
        onOSCMessage?("Received: \(address) \(message.values)")

        // Extract float value from message
        guard let firstValue = message.values.first else { return }
        let floatValue: Float?

        if let f = firstValue as? Float {
            floatValue = f
        } else if let d = firstValue as? Double {
            floatValue = Float(d)
        } else if let i = firstValue as? Int32 {
            floatValue = Float(i)
        } else if let i = firstValue as? Int {
            floatValue = Float(i)
        } else {
            floatValue = nil
        }

        // Parse volume feedback
        if address.hasPrefix("/1/volume") {
            if let channelStr = address.components(separatedBy: "volume").last,
               let channel = Int(channelStr),
               let value = floatValue {
                onVolumeChange?(channel - 1, value)
            }
        }

        // Parse mute feedback
        else if address.contains("/mute/") {
            if let parts = parseChannelAddress(address, pattern: "mute"),
               let value = floatValue {
                onMuteChange?(parts.channel - 1, value > 0.5)
            }
        }

        // Parse solo feedback
        else if address.contains("/solo/") {
            if let parts = parseChannelAddress(address, pattern: "solo"),
               let value = floatValue {
                onSoloChange?(parts.channel - 1, value > 0.5)
            }
        }

        // Parse master volume
        else if address == "/1/mastervolume" || address == "/1/mastervolumeVal" {
            if let value = floatValue {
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
