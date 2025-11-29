import Foundation
import Observation

/// Root application state containing all sub-states
@Observable
final class AppState {
    var device = DeviceState()
    var mixer = MixerState()
    var profile = ProfileState()
    var config = AppConfiguration()

    /// Activity log for debugging
    var activityLog: [ActivityLogEntry] = []

    func log(_ message: String, type: ActivityLogEntry.LogType = .info) {
        let entry = ActivityLogEntry(message: message, type: type)
        activityLog.append(entry)

        // Keep log bounded
        if activityLog.count > 500 {
            activityLog.removeFirst(100)
        }
    }
}

struct ActivityLogEntry: Identifiable {
    let id = UUID()
    let timestamp = Date()
    let message: String
    let type: LogType

    enum LogType: String {
        case info = "INFO"
        case midi = "MIDI"
        case osc = "OSC"
        case error = "ERROR"
        case warning = "WARN"
    }
}
