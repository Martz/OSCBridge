import SwiftUI

struct MainView: View {
    @Environment(AppState.self) private var appState
    @State private var bridgeController = BridgeController()
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            // Header with connection status
            HeaderView(bridgeController: bridgeController)

            Divider()

            // Main content
            TabView(selection: $selectedTab) {
                MixerView(bridgeController: bridgeController)
                    .tabItem {
                        Label("Mixer", systemImage: "slider.horizontal.3")
                    }
                    .tag(0)

                ActivityLogView()
                    .tabItem {
                        Label("Activity", systemImage: "list.bullet.rectangle")
                    }
                    .tag(1)

                ProfileSelectorView(bridgeController: bridgeController)
                    .tabItem {
                        Label("Profiles", systemImage: "square.stack.3d.up")
                    }
                    .tag(2)
            }
            .padding()
        }
        .frame(minWidth: 700, minHeight: 500)
        .task {
            bridgeController.configure(with: appState)
            await bridgeController.start()
            // Sync Faderport to initial profile after startup
            try? await Task.sleep(for: .milliseconds(500))
            bridgeController.syncFaderportToProfile()
        }
    }
}

// MARK: - Header View

struct HeaderView: View {
    let bridgeController: BridgeController

    @Environment(AppState.self) private var appState

    var body: some View {
        HStack(spacing: 20) {
            // MIDI Status
            ConnectionStatusView(
                title: "MIDI",
                deviceName: appState.device.deviceName ?? "Faderport 8",
                isConnected: appState.device.isConnected,
                error: appState.device.connectionError
            )

            Divider()
                .frame(height: 30)

            // OSC Status
            ConnectionStatusView(
                title: "OSC",
                deviceName: "TotalMix FX",
                isConnected: appState.mixer.isConnected,
                error: appState.mixer.connectionError
            )

            Spacer()

            // Current Profile
            if let profile = appState.profile.currentProfile {
                Label(profile.name, systemImage: "square.stack.3d.up")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Reconnect button
            Button {
                Task {
                    bridgeController.stop()
                    try? await Task.sleep(for: .milliseconds(500))
                    await bridgeController.start()
                }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .help("Reconnect devices")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

// MARK: - Connection Status

struct ConnectionStatusView: View {
    let title: String
    let deviceName: String
    let isConnected: Bool
    let error: String?

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isConnected ? .green : .red)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(deviceName)
                    .font(.caption2)
            }
        }
        .help(error ?? (isConnected ? "Connected" : "Disconnected"))
    }
}

// MARK: - Mixer View

struct MixerView: View {
    @Environment(AppState.self) private var appState
    let bridgeController: BridgeController

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Bus selector
            HStack {
                Text("Bus:")
                    .foregroundStyle(.secondary)

                Picker("Bus", selection: Binding(
                    get: { appState.mixer.currentBus },
                    set: { appState.mixer.currentBus = $0 }
                )) {
                    ForEach(TotalMixBus.allCases) { bus in
                        Text(bus.rawValue).tag(bus)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 300)

                Spacer()

                Text("Bank: \(appState.mixer.bankOffset / 8 + 1)")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            // Fader strip
            HStack(spacing: 12) {
                ForEach(0..<8, id: \.self) { index in
                    FaderChannelView(
                        index: index,
                        volume: appState.device.faderPositions[index],
                        muted: appState.device.muteStates[index],
                        soloed: appState.device.soloStates[index],
                        onValueChange: { newValue in
                            handleFaderChange(index: index, value: newValue)
                        }
                    )
                }
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func handleFaderChange(index: Int, value: Float) {
        // Update the device state
        appState.device.updateFader(index, value: value)

        // Send MIDI to move the motorised fader on the Faderport
        bridgeController.midiService.sendFaderPosition(fader: index, value: value)
    }
}

// MARK: - Fader Channel

struct FaderChannelView: View {
    let index: Int
    let volume: Float
    let muted: Bool
    let soloed: Bool
    var onValueChange: ((Float) -> Void)?

    @State private var isDragging = false

    var body: some View {
        VStack(spacing: 8) {
            // Channel number
            Text("\(index + 1)")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Fader representation (interactive)
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    // Track background (larger hit area)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(nsColor: .separatorColor).opacity(0.3))
                        .frame(width: 30)

                    // Track
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(nsColor: .separatorColor))
                        .frame(width: 4)

                    // Fill
                    RoundedRectangle(cornerRadius: 2)
                        .fill(muted ? .red.opacity(0.5) : .accentColor)
                        .frame(width: 4, height: geo.size.height * CGFloat(volume))

                    // Knob
                    RoundedRectangle(cornerRadius: 2)
                        .fill(isDragging ? Color.accentColor : Color.primary)
                        .frame(width: 28, height: 10)
                        .shadow(color: .black.opacity(0.2), radius: isDragging ? 2 : 1)
                        .offset(y: -geo.size.height * CGFloat(volume) + 5)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            isDragging = true
                            // Calculate new value based on drag position
                            // Y increases downward, so invert: top = 1.0, bottom = 0.0
                            let height = geo.size.height
                            let yPosition = gesture.location.y
                            let newValue = Float(1.0 - (yPosition / height))
                            let clampedValue = min(max(newValue, 0.0), 1.0)
                            onValueChange?(clampedValue)
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
            }
            .frame(height: 150)

            // dB value
            Text(ValueConverter.formatDecibels(ValueConverter.oscToDecibels(volume)))
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)

            // Mute/Solo indicators
            HStack(spacing: 4) {
                Circle()
                    .fill(muted ? .red : .gray.opacity(0.3))
                    .frame(width: 8, height: 8)

                Circle()
                    .fill(soloed ? .yellow : .gray.opacity(0.3))
                    .frame(width: 8, height: 8)
            }
        }
        .frame(width: 50)
    }
}

// MARK: - Activity Log

struct ActivityLogView: View {
    @Environment(AppState.self) private var appState
    @State private var autoScroll = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Activity Log")
                    .font(.headline)

                Spacer()

                Toggle("Auto-scroll", isOn: $autoScroll)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Button {
                    copyLogToClipboard()
                } label: {
                    Label("Copy All", systemImage: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help("Copy all log entries to clipboard")

                Button("Clear") {
                    appState.activityLog.removeAll()
                }
                .buttonStyle(.borderless)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(appState.activityLog) { entry in
                            LogEntryView(entry: entry)
                                .id(entry.id)
                        }
                    }
                    .textSelection(.enabled)
                    .padding(.vertical, 4)
                }
                .onChange(of: appState.activityLog.count) { _, _ in
                    if autoScroll, let last = appState.activityLog.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 4))

            // Entry count
            Text("\(appState.activityLog.count) entries")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func copyLogToClipboard() {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"

        let logText = appState.activityLog.map { entry in
            let timestamp = formatter.string(from: entry.timestamp)
            let type = entry.type.rawValue.uppercased().padding(toLength: 5, withPad: " ", startingAt: 0)
            return "\(timestamp) [\(type)] \(entry.message)"
        }.joined(separator: "\n")

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(logText, forType: .string)
    }
}

struct LogEntryView: View {
    let entry: ActivityLogEntry

    private var typeColor: Color {
        switch entry.type {
        case .info: return .primary
        case .midi: return .blue
        case .osc: return .green
        case .error: return .red
        case .warning: return .orange
        }
    }

    private var typePrefix: String {
        switch entry.type {
        case .info: return "INFO"
        case .midi: return "MIDI"
        case .osc: return "OSC"
        case .error: return "ERR"
        case .warning: return "WARN"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(formatTimestamp(entry.timestamp))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)

            Text(typePrefix)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(typeColor)
                .frame(width: 35, alignment: .leading)

            Text(entry.message)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
    }

    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

// MARK: - Profile Selector

struct ProfileSelectorView: View {
    @Environment(AppState.self) private var appState
    let bridgeController: BridgeController

    @State private var showingNewProfile = false
    @State private var editingProfile: Profile?
    @State private var showingDeleteConfirmation = false
    @State private var profileToDelete: Profile?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header with title and action buttons
            HStack {
                Text("Control Profiles")
                    .font(.headline)

                Spacer()

                Button {
                    showingNewProfile = true
                } label: {
                    Label("New", systemImage: "plus")
                }
                .buttonStyle(.borderless)
            }

            // Profile list
            List(selection: Binding(
                get: { appState.profile.currentProfile?.id },
                set: { id in
                    if let id, let profile = appState.profile.availableProfiles.first(where: { $0.id == id }) {
                        appState.profile.currentProfile = profile
                        // Sync Faderport to new profile
                        bridgeController.syncFaderportToProfile()
                    }
                }
            )) {
                ForEach(appState.profile.availableProfiles) { profile in
                    ProfileRowView(
                        profile: profile,
                        isSelected: appState.profile.currentProfile?.id == profile.id,
                        onEdit: { editingProfile = profile },
                        onDuplicate: { _ = appState.profile.duplicateProfile(profile) },
                        onDelete: {
                            profileToDelete = profile
                            showingDeleteConfirmation = true
                        }
                    )
                    .tag(profile.id)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))

            // Current profile details
            if let current = appState.profile.currentProfile {
                ProfileDetailView(profile: current)
            }
        }
        .sheet(isPresented: $showingNewProfile) {
            ProfileEditorView(mode: .create) { newProfile in
                appState.profile.addProfile(newProfile)
                appState.profile.currentProfile = newProfile
                // Sync Faderport to new profile
                bridgeController.syncFaderportToProfile()
            }
        }
        .sheet(item: $editingProfile) { profile in
            ProfileEditorView(mode: .edit(profile)) { updatedProfile in
                appState.profile.updateProfile(updatedProfile)
                // If editing the current profile, sync Faderport
                if appState.profile.currentProfile?.id == updatedProfile.id {
                    bridgeController.syncFaderportToProfile()
                }
            }
        }
        .alert("Delete Profile", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) {
                profileToDelete = nil
            }
            Button("Delete", role: .destructive) {
                if let profile = profileToDelete {
                    appState.profile.deleteProfile(profile)
                }
                profileToDelete = nil
            }
        } message: {
            if let profile = profileToDelete {
                Text("Are you sure you want to delete \"\(profile.name)\"? This cannot be undone.")
            }
        }
    }
}

struct ProfileRowView: View {
    let profile: Profile
    let isSelected: Bool
    var onEdit: () -> Void
    var onDuplicate: () -> Void
    var onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(profile.name)
                    .font(.body)
                    .fontWeight(isSelected ? .semibold : .regular)

                HStack(spacing: 12) {
                    Label(profile.bus.rawValue, systemImage: profile.bus.icon)
                    Label("Ch \(profile.channelRange)", systemImage: "number")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if isHovering {
                HStack(spacing: 4) {
                    Button {
                        onEdit()
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .buttonStyle(.borderless)
                    .help("Edit profile")

                    Button {
                        onDuplicate()
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("Duplicate profile")

                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
                    .help("Delete profile")
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

struct ProfileDetailView: View {
    let profile: Profile

    var body: some View {
        GroupBox("Active Profile: \(profile.name)") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 20) {
                    DetailItem(label: "Bus", value: profile.bus.rawValue, icon: profile.bus.icon)
                    DetailItem(label: "Channels", value: profile.channelRange, icon: "number")
                }

                Divider()

                Text("Fader Mappings")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 4) {
                    ForEach(profile.faderMappings, id: \.faderIndex) { mapping in
                        Text("F\(mapping.faderIndex + 1): Ch\(profile.startChannel + mapping.faderIndex)")
                            .font(.system(size: 10, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
            .padding(8)
        }
    }
}

struct DetailItem: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
            Text("\(label):")
                .foregroundStyle(.secondary)
            Text(value)
                .fontWeight(.medium)
        }
        .font(.caption)
    }
}

// MARK: - Profile Editor

struct ProfileEditorView: View {
    enum Mode: Identifiable {
        case create
        case edit(Profile)

        var id: String {
            switch self {
            case .create: return "create"
            case .edit(let profile): return profile.id.uuidString
            }
        }
    }

    let mode: Mode
    let onSave: (Profile) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var bus: Profile.BusType = .input
    @State private var startChannel: Int = 1

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var title: String {
        isEditing ? "Edit Profile" : "New Profile"
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    init(mode: Mode, onSave: @escaping (Profile) -> Void) {
        self.mode = mode
        self.onSave = onSave
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            // Form
            Form {
                Section("Profile Details") {
                    TextField("Name", text: $name)
                        .textFieldStyle(.roundedBorder)

                    Picker("Bus Type", selection: $bus) {
                        ForEach(Profile.BusType.allCases) { busType in
                            Label(busType.rawValue, systemImage: busType.icon)
                                .tag(busType)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Starting Channel", selection: $startChannel) {
                        ForEach([1, 9, 17], id: \.self) { start in
                            Text("Channels \(start)-\(start + 7)").tag(start)
                        }
                    }
                }

                Section("Channel Mapping Preview") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                        ForEach(0..<8, id: \.self) { i in
                            VStack(spacing: 2) {
                                Text("Fader \(i + 1)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text("Ch \(startChannel + i)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.accentColor.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .padding()

            Divider()

            // Footer buttons
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(isEditing ? "Save" : "Create") {
                    save()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!isValid)
            }
            .padding()
        }
        .frame(width: 400, height: 420)
        .onAppear {
            if case .edit(let profile) = mode {
                name = profile.name
                bus = profile.bus
                startChannel = profile.startChannel
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)

        let profile: Profile
        if case .edit(let existing) = mode {
            // Keep the same ID when editing
            profile = Profile(
                id: existing.id,
                name: trimmedName,
                bus: bus,
                startChannel: startChannel,
                faderMappings: Profile.create(name: trimmedName, bus: bus, startChannel: startChannel).faderMappings,
                buttonMappings: Profile.create(name: trimmedName, bus: bus, startChannel: startChannel).buttonMappings
            )
        } else {
            profile = Profile.create(name: trimmedName, bus: bus, startChannel: startChannel)
        }

        onSave(profile)
        dismiss()
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        TabView {
            OSCSettingsView()
                .tabItem {
                    Label("OSC", systemImage: "network")
                }

            MIDISettingsView()
                .tabItem {
                    Label("MIDI", systemImage: "pianokeys")
                }

            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }
        }
        .frame(width: 450, height: 300)
    }
}

struct OSCSettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Form {
            TextField("Host Address:", text: Binding(
                get: { appState.config.oscHostAddress },
                set: { appState.config.oscHostAddress = $0 }
            ))

            TextField("Send Port:", value: Binding(
                get: { appState.config.oscSendPort },
                set: { appState.config.oscSendPort = $0 }
            ), format: .number)

            TextField("Receive Port:", value: Binding(
                get: { appState.config.oscReceivePort },
                set: { appState.config.oscReceivePort = $0 }
            ), format: .number)
        }
        .padding()
    }
}

struct MIDISettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Form {
            TextField("Device Name:", text: Binding(
                get: { appState.config.preferredMIDIDeviceName },
                set: { appState.config.preferredMIDIDeviceName = $0 }
            ))

            Toggle("Auto-connect on launch", isOn: Binding(
                get: { appState.config.autoConnectMIDI },
                set: { appState.config.autoConnectMIDI = $0 }
            ))

            Toggle("Enable motorised fader feedback", isOn: Binding(
                get: { appState.config.enableMotorFeedback },
                set: { appState.config.enableMotorFeedback = $0 }
            ))
        }
        .padding()
    }
}

struct GeneralSettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Form {
            Toggle("Auto-reconnect on disconnect", isOn: Binding(
                get: { appState.config.autoReconnect },
                set: { appState.config.autoReconnect = $0 }
            ))

            Toggle("Enable activity logging", isOn: Binding(
                get: { appState.config.enableLogging },
                set: { appState.config.enableLogging = $0 }
            ))
        }
        .padding()
    }
}

#Preview {
    MainView()
        .environment(AppState())
}
