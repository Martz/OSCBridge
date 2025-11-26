import Foundation
import Observation

/// Application configuration and preferences
@Observable
final class AppConfiguration {
    // OSC Settings
    var oscHostAddress: String = "127.0.0.1"
    var oscSendPort: Int = 7001
    var oscReceivePort: Int = 9001

    // MIDI Settings
    var preferredMIDIDeviceName: String = "PreSonus FP8"
    var autoConnectMIDI: Bool = true

    // Behaviour
    var autoReconnect: Bool = true
    var reconnectDelaySeconds: Double = 2.0
    var enableLogging: Bool = true

    // Fader Settings
    var faderDebounceMs: Int = 10
    var enableMotorFeedback: Bool = true

    /// Load configuration from UserDefaults
    func load() {
        let defaults = UserDefaults.standard

        if let host = defaults.string(forKey: "oscHostAddress") {
            oscHostAddress = host
        }
        oscSendPort = defaults.integer(forKey: "oscSendPort") != 0
            ? defaults.integer(forKey: "oscSendPort") : 7001
        oscReceivePort = defaults.integer(forKey: "oscReceivePort") != 0
            ? defaults.integer(forKey: "oscReceivePort") : 9001

        if let device = defaults.string(forKey: "preferredMIDIDeviceName") {
            preferredMIDIDeviceName = device
        }
        autoConnectMIDI = defaults.bool(forKey: "autoConnectMIDI")
        autoReconnect = defaults.bool(forKey: "autoReconnect")
        enableLogging = defaults.bool(forKey: "enableLogging")
        enableMotorFeedback = defaults.bool(forKey: "enableMotorFeedback")
    }

    /// Save configuration to UserDefaults
    func save() {
        let defaults = UserDefaults.standard

        defaults.set(oscHostAddress, forKey: "oscHostAddress")
        defaults.set(oscSendPort, forKey: "oscSendPort")
        defaults.set(oscReceivePort, forKey: "oscReceivePort")
        defaults.set(preferredMIDIDeviceName, forKey: "preferredMIDIDeviceName")
        defaults.set(autoConnectMIDI, forKey: "autoConnectMIDI")
        defaults.set(autoReconnect, forKey: "autoReconnect")
        defaults.set(enableLogging, forKey: "enableLogging")
        defaults.set(enableMotorFeedback, forKey: "enableMotorFeedback")
    }
}
