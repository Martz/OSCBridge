import Foundation

/// Manages loading and saving of control profiles
actor ProfileManager {
    private let fileManager = FileManager.default
    private var profilesDirectory: URL?
    private var isSetup = false

    init() {
        // Setup happens lazily on first use
    }

    private func ensureSetup() {
        guard !isSetup else { return }
        isSetup = true

        guard let appSupport = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else { return }

        let profilesDir = appSupport
            .appendingPathComponent("OSCBridge", isDirectory: true)
            .appendingPathComponent("Profiles", isDirectory: true)

        do {
            try fileManager.createDirectory(
                at: profilesDir,
                withIntermediateDirectories: true
            )
            profilesDirectory = profilesDir
        } catch {
            print("Failed to create profiles directory: \(error)")
        }
    }

    /// Load all profiles from disk
    func loadAllProfiles() async throws -> [Profile] {
        ensureSetup()

        guard let directory = profilesDirectory else {
            return defaultProfiles()
        }

        let contents = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )

        let jsonFiles = contents.filter { $0.pathExtension == "json" }

        var profiles: [Profile] = []
        let decoder = JSONDecoder()

        for file in jsonFiles {
            do {
                let data = try Data(contentsOf: file)
                let profile = try decoder.decode(Profile.self, from: data)
                profiles.append(profile)
            } catch {
                print("Failed to load profile \(file.lastPathComponent): \(error)")
            }
        }

        // If no profiles found, return defaults
        if profiles.isEmpty {
            profiles = defaultProfiles()
            // Save defaults for next time
            for profile in profiles {
                try? await save(profile: profile)
            }
        }

        return profiles.sorted { $0.name < $1.name }
    }

    /// Save a profile to disk
    func save(profile: Profile) async throws {
        ensureSetup()

        guard let directory = profilesDirectory else {
            throw ProfileError.directoryNotFound
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let data = try encoder.encode(profile)

        let filename = sanitiseFilename(profile.name) + ".json"
        let fileURL = directory.appendingPathComponent(filename)

        try data.write(to: fileURL)
    }

    /// Delete a profile
    func delete(profile: Profile) async throws {
        ensureSetup()

        guard let directory = profilesDirectory else {
            throw ProfileError.directoryNotFound
        }

        let filename = sanitiseFilename(profile.name) + ".json"
        let fileURL = directory.appendingPathComponent(filename)

        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
        }
    }

    /// Duplicate a profile with a new name
    func duplicate(profile: Profile, newName: String) async throws -> Profile {
        let newProfile = Profile(
            id: UUID(),
            name: newName,
            bus: profile.bus,
            bankOffset: profile.bankOffset,
            faderMappings: profile.faderMappings,
            buttonMappings: profile.buttonMappings
        )

        try await save(profile: newProfile)
        return newProfile
    }

    /// Export profile to a specific location
    func export(profile: Profile, to url: URL) async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let data = try encoder.encode(profile)
        try data.write(to: url)
    }

    /// Import profile from a file
    func importProfile(from url: URL) async throws -> Profile {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(Profile.self, from: data)

        // Assign new ID to avoid conflicts
        let profile = Profile(
            id: UUID(),
            name: decoded.name,
            bus: decoded.bus,
            bankOffset: decoded.bankOffset,
            faderMappings: decoded.faderMappings,
            buttonMappings: decoded.buttonMappings
        )

        try await save(profile: profile)
        return profile
    }

    // MARK: - Helpers

    private func sanitiseFilename(_ name: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>")
        return name
            .components(separatedBy: invalidCharacters)
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespaces)
    }

    private func defaultProfiles() -> [Profile] {
        [
            Profile.inputChannelsDefault,
            Profile.playbackChannelsDefault
        ]
    }
}

enum ProfileError: LocalizedError {
    case directoryNotFound
    case profileNotFound
    case invalidData

    var errorDescription: String? {
        switch self {
        case .directoryNotFound:
            return "Profile directory not found"
        case .profileNotFound:
            return "Profile not found"
        case .invalidData:
            return "Invalid profile data"
        }
    }
}
