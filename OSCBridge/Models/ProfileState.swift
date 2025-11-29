import Foundation
import Observation

/// State for control mapping profiles
@Observable
final class ProfileState {
    var availableProfiles: [Profile] = []
    var currentProfile: Profile?
    var isLoading = false
    var loadError: String?

    init() {
        loadDefaultProfiles()
    }

    private func loadDefaultProfiles() {
        availableProfiles = Profile.defaultProfiles
        currentProfile = availableProfiles.first
    }

    /// Add a new profile
    func addProfile(_ profile: Profile) {
        availableProfiles.append(profile)
        availableProfiles.sort { $0.name < $1.name }
    }

    /// Update an existing profile
    func updateProfile(_ profile: Profile) {
        if let index = availableProfiles.firstIndex(where: { $0.id == profile.id }) {
            availableProfiles[index] = profile
            if currentProfile?.id == profile.id {
                currentProfile = profile
            }
        }
    }

    /// Delete a profile
    func deleteProfile(_ profile: Profile) {
        availableProfiles.removeAll { $0.id == profile.id }
        if currentProfile?.id == profile.id {
            currentProfile = availableProfiles.first
        }
    }

    /// Duplicate a profile
    func duplicateProfile(_ profile: Profile) -> Profile {
        let newProfile = Profile(
            id: UUID(),
            name: "\(profile.name) Copy",
            bus: profile.bus,
            startChannel: profile.startChannel,
            faderMappings: profile.faderMappings,
            buttonMappings: profile.buttonMappings
        )
        addProfile(newProfile)
        return newProfile
    }
}

struct Profile: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var name: String
    var bus: BusType
    var startChannel: Int  // 1-based channel number (1, 9, 17, etc.)
    var faderMappings: [FaderMapping]
    var buttonMappings: [ButtonMapping]

    /// Computed bank offset for TotalMix (0-based)
    var bankOffset: Int {
        startChannel - 1
    }

    /// Channel range description
    var channelRange: String {
        let end = startChannel + 7
        return "\(startChannel)-\(end)"
    }

    enum BusType: String, Codable, CaseIterable, Identifiable {
        case input = "Input"
        case playback = "Playback"
        case output = "Output"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .input: return "mic"
            case .playback: return "play.circle"
            case .output: return "speaker.wave.2"
            }
        }

        var oscAddress: String {
            switch self {
            case .input: return "/1/busInput"
            case .playback: return "/1/busPlayback"
            case .output: return "/1/busOutput"
            }
        }
    }

    struct FaderMapping: Codable, Equatable, Hashable {
        let faderIndex: Int
        let oscAddress: String
    }

    struct ButtonMapping: Codable, Equatable, Hashable {
        let buttonType: String
        let channelIndex: Int
        let oscAddress: String
    }

    /// Create a profile with auto-generated mappings
    static func create(
        name: String,
        bus: BusType,
        startChannel: Int
    ) -> Profile {
        Profile(
            id: UUID(),
            name: name,
            bus: bus,
            startChannel: startChannel,
            faderMappings: (0..<8).map { i in
                let channel = startChannel + i
                return FaderMapping(faderIndex: i, oscAddress: "/1/volume\(channel)")
            },
            buttonMappings: (0..<8).flatMap { i in
                let channel = startChannel + i
                return [
                    ButtonMapping(buttonType: "mute", channelIndex: i, oscAddress: "/1/mute/\(channel)/1"),
                    ButtonMapping(buttonType: "solo", channelIndex: i, oscAddress: "/1/solo/\(channel)/1")
                ]
            }
        )
    }
}

extension Profile {
    /// All default profiles
    static var defaultProfiles: [Profile] {
        [
            .create(name: "Input Channels 1-8", bus: .input, startChannel: 1),
            .create(name: "Input Channels 9-16", bus: .input, startChannel: 9),
            .create(name: "Playback Channels 1-8", bus: .playback, startChannel: 1),
            .create(name: "Playback Channels 9-16", bus: .playback, startChannel: 9),
            .create(name: "Output Channels 1-8", bus: .output, startChannel: 1),
        ]
    }
}
