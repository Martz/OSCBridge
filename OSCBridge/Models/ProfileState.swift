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
        availableProfiles = [
            Profile.inputChannelsDefault,
            Profile.playbackChannelsDefault
        ]
        currentProfile = availableProfiles.first
    }
}

struct Profile: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var bus: String
    var bankOffset: Int
    var faderMappings: [FaderMapping]
    var buttonMappings: [ButtonMapping]

    struct FaderMapping: Codable, Equatable {
        let faderIndex: Int
        let oscAddress: String
    }

    struct ButtonMapping: Codable, Equatable {
        let buttonType: String
        let channelIndex: Int
        let oscAddress: String
    }
}

extension Profile {
    /// Default profile for Input channels 1-8
    static var inputChannelsDefault: Profile {
        Profile(
            id: UUID(),
            name: "Input Channels 1-8",
            bus: "input",
            bankOffset: 0,
            faderMappings: (0..<8).map { i in
                FaderMapping(faderIndex: i, oscAddress: "/1/volume\(i + 1)")
            },
            buttonMappings: (0..<8).flatMap { i in
                [
                    ButtonMapping(buttonType: "mute", channelIndex: i, oscAddress: "/1/mute/\(i + 1)/1"),
                    ButtonMapping(buttonType: "solo", channelIndex: i, oscAddress: "/1/solo/\(i + 1)/1")
                ]
            }
        )
    }

    /// Default profile for Playback channels 1-8
    static var playbackChannelsDefault: Profile {
        Profile(
            id: UUID(),
            name: "Playback Channels 1-8",
            bus: "playback",
            bankOffset: 0,
            faderMappings: (0..<8).map { i in
                FaderMapping(faderIndex: i, oscAddress: "/1/volume\(i + 1)")
            },
            buttonMappings: (0..<8).flatMap { i in
                [
                    ButtonMapping(buttonType: "mute", channelIndex: i, oscAddress: "/1/mute/\(i + 1)/1"),
                    ButtonMapping(buttonType: "solo", channelIndex: i, oscAddress: "/1/solo/\(i + 1)/1")
                ]
            }
        )
    }
}
