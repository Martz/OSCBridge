# CLAUDE.md - AI Agent Instructions for OSCBridge

This document provides instructions for AI agents (Claude, etc.) working on the OSCBridge codebase.

## Project Overview

OSCBridge is a native macOS application that bridges PreSonus Faderport 8 control surfaces to RME TotalMix FX via OSC (Open Sound Control). It enables bidirectional control between the physical Faderport hardware and TotalMix software mixer.

**Current Status**: Working proof of concept with bidirectional fader control, profile management, and activity logging.

## Technology Stack

| Component | Technology |
|-----------|------------|
| Language | Swift 6 |
| UI Framework | SwiftUI |
| Architecture | MVVM with @Observable |
| MIDI Library | MIDIKit (orchetect) |
| OSC Library | OSCKit (orchetect) |
| Minimum macOS | 14.0 |

## Project Structure

```
OSCBridge/
├── OSCBridge/
│   ├── App/
│   │   └── OSCBridgeApp.swift      # App entry point
│   ├── Models/
│   │   ├── AppState.swift          # Root @Observable state
│   │   ├── DeviceState.swift       # Faderport connection state
│   │   ├── MixerState.swift        # TotalMix state (volumes, mutes)
│   │   ├── ProfileState.swift      # Profile management
│   │   └── AppConfiguration.swift  # User settings
│   ├── Services/
│   │   ├── BridgeController.swift  # Main MIDI↔OSC bridge logic
│   │   ├── MIDIService.swift       # Faderport MIDI communication
│   │   └── OSCService.swift        # TotalMix OSC communication
│   ├── Utilities/
│   │   ├── ValueConverter.swift    # dB/linear/OSC conversions
│   │   └── ProfileManager.swift    # Profile persistence
│   └── Views/
│       └── MainView.swift          # All SwiftUI views
├── scripts/
│   └── test-multi-controller.sh    # OSC multi-controller test
└── Documentation (*.md files)
```

## Key Architecture Concepts

### Data Flow

```
Faderport 8 (MIDI) ←→ MIDIService ←→ BridgeController ←→ OSCService ←→ TotalMix FX (OSC)
                                           ↑
                                       AppState
                                           ↑
                                      SwiftUI Views
```

### Threading Model

- **MIDI callbacks** run on background threads (MIDIKit)
- **OSC callbacks** run on background threads (OSCKit)
- **UI updates** must be dispatched to main thread
- **Timers** require main thread RunLoop

**Important**: Always wrap MIDI/OSC callbacks in `DispatchQueue.main.async` before updating UI state or scheduling timers.

### State Management

- `AppState` is the root @Observable containing all sub-states
- `DeviceState` - Faderport connection, fader positions, mute/solo states
- `MixerState` - TotalMix volumes, current bus, bank offset
- `ProfileState` - Available profiles, current profile selection

## Coding Conventions

### Swift Style

- Use British English spelling in comments and documentation
- Avoid excessive use of hyphens in prose
- Prefer TypeScript-style explicit types over `Any`
- Use `@Observable` macro (not older `ObservableObject`)
- Follow Swift 6 strict concurrency rules

### Commit Messages

Use Conventional Commits format:
```
feat: add new feature
fix: resolve bug
docs: update documentation
refactor: code restructuring
```

### File Organisation

- One major view per section in MainView.swift (use `// MARK: -` comments)
- Models are small, focused @Observable classes
- Services are classes handling external communication (MIDI, OSC)

## Common Tasks

### Adding a New Profile Field

1. Update `Profile` struct in `ProfileState.swift`
2. Update `ProfileEditorView` in `MainView.swift`
3. Update `ProfileManager` if it constructs profiles manually
4. Update default profiles in `Profile.defaultProfiles`

### Adding OSC Commands

1. Add method to `OSCService.swift`
2. Call from `BridgeController.swift` in appropriate handler
3. Remember: TotalMix requires bus selection before volume commands

### Debugging MIDI/OSC Flow

1. Check Activity Log tab in the app
2. Look for "Sent:" and "Received:" OSC messages
3. Look for MIDI pitch bend messages
4. Use "Copy All" button to export logs

## Important Technical Details

### TotalMix OSC Protocol

- **Port 7001**: TotalMix listens for commands
- **Port 9001**: TotalMix sends feedback
- **Bus Selection Required**: Must send `/1/busInput`, `/1/busPlayback`, or `/1/busOutput` before volume commands
- **Toggle Commands**: Mute/solo are toggles, not absolute values
- **Value Range**: 0.0 to 1.0 (float)

### Faderport MIDI Protocol

- **Fader Position**: Pitch Bend messages on channels 0-7
- **Buttons**: Note On/Off messages
- **Encoder**: Control Change message (controller 60)
- **Motorised Feedback**: Send Pitch Bend to move faders

### Feedback Loop Prevention

The `BridgeController` uses two sets to prevent echo:
- `ignoreMIDIFaders` - Faders currently being updated by OSC
- `ignoreOSCChannels` - Channels currently being updated by MIDI

Both use a 50ms window before re-enabling.

## Common Gotchas

### Timer Not Firing

If `Timer.scheduledTimer` doesn't fire, ensure the code runs on main thread:
```swift
DispatchQueue.main.async {
    Timer.scheduledTimer(withTimeInterval: 0.01, repeats: false) { _ in
        // This will now fire
    }
}
```

### OSC Not Reaching TotalMix

Check in order:
1. Is TotalMix running with OSC enabled?
2. Is bus selection being sent before volume?
3. Is the profile correctly configured?
4. Check Activity Log for "Sent:" messages

### SwiftUI View Not Updating

Ensure state changes happen on main thread:
```swift
DispatchQueue.main.async {
    self.appState?.device.updateFader(index, value: value)
}
```

## Testing

### Manual Testing Checklist

- [ ] Move Faderport fader → TotalMix volume changes
- [ ] Move TotalMix fader → Faderport motor moves
- [ ] Press mute button → Channel mutes
- [ ] Switch profiles → Mappings change
- [ ] Activity log shows MIDI and OSC messages

### Multi-Controller Testing

Run `scripts/test-multi-controller.sh` to test TotalMix multi-controller OSC feature for absolute addressing.

## Documentation Files

| File | Purpose |
|------|---------|
| README.md | Project overview and quick start |
| PROJECT_PLAN.md | Detailed architecture and phases |
| TOTALMIX_OSC_RESEARCH.md | TotalMix OSC protocol research |
| TOTALMIX_COMMAND_REFERENCE.md | OSC command reference |
| MULTI_CONTROLLER_RESEARCH.md | Multi-controller workaround research |

## Build and Run

```bash
# Build from command line
xcodebuild -scheme OSCBridge -configuration Debug build

# Or open in Xcode
open OSCBridge.xcodeproj
```

## Dependencies

Managed via Swift Package Manager:
- OSCKit: https://github.com/orchetect/OSCKit
- MIDIKit: https://github.com/orchetect/MIDIKit
